-- 등반 조작 (클라이언트)
-- 원리: 등반·덩굴·미끄럼틀 중에는 캐릭터를 "경로 위의 한 점"에 고정하고 그 점을 입력으로 움직인다.
--   기둥: (각도, 높이) 원통 좌표   덩굴: 높이 하나   미끄럼틀: 경로 거리 하나
-- 물리로 손발을 붙이는 방식보다 단순하고, 휴대폰에서 버튼 하나로 조작하기 쉽다.
-- 캐릭터 이동은 Roblox 기본 구조대로 클라이언트가 하고, 서버(ClimbServer)가 모드·속도·낙하를 따로 판정한다.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("WTShared")
local Config = require(Shared:WaitForChild("WTConfig"))
local Geometry = require(Shared:WaitForChild("Geometry"))
local Action = ReplicatedStorage:WaitForChild("WTRemotes"):WaitForChild("Action") :: RemoteEvent

local player = Players.LocalPlayer
local ClimbController = {}

local C = Config.Climb
local CAM = Config.Camera
local R = Config.TrunkRadius
local HEAD = 2.5 -- 몸 중심 → 머리 끝
local CLIMB_GROUP = "WTClimber"
local NORMAL_GROUP = "WTPlayers"

-- HUD가 읽는 상태
ClimbController.state = {
	mode = "none",
	height = 0,
	drop = 0, -- 공중에서 떨어진 높이 (발판에 닿기 전까지)
	vertical = 0, -- -1 ~ 1
	nearTrunk = false,
	nearVine = false,
	nearSlide = false,
	trunkGap = -1, -- 진단: 기둥 표면까지 수평 거리
	pushTime = 0, -- 진단: 기둥 쪽으로 민 시간
	inputSrc = "?", -- 진단: pm = PlayerModule, md = MoveDirection 예비, none = 입력 없음
}

local hold = { up = false, down = false }
function ClimbController.setHold(name: string, on: boolean)
	hold[name] = on
end

local controls = nil
task.spawn(function()
	local ok, mod = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
	end)
	if ok and mod then
		controls = mod:GetControls()
	end
end)

-- 캐릭터별 상태
local character: Model? = nil
local humanoid: Humanoid? = nil
local hrp: BasePart? = nil
local alignPos: AlignPosition? = nil
local alignOri: AlignOrientation? = nil
local climbTrack: AnimationTrack? = nil
local sitTrack: AnimationTrack? = nil
local feetOff = 3

local mode = "none"
local trunkAngle, trunkY = 0, 0
local vineIndex, vineY = 0, 0
local slideIndex, slideS = 0, 0
local slideCooldown = 0
local grabCooldown = 0
local pushTime = 0
local vinePush = 0
local inAir, airMaxY = false, 0
local lastVertical = 0

local camCF: CFrame? = nil
local lookAhead = 0

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function moveInput(): (number, number)
	local mv = Vector3.zero
	if controls then
		local ok, v = pcall(function()
			return controls:GetMoveVector()
		end)
		if ok and typeof(v) == "Vector3" then
			mv = v
		end
	end
	ClimbController.state.inputSrc = if controls then "pm" else "none"
	-- 예비 경로: PlayerModule 입력을 못 받으면 Humanoid.MoveDirection을 등반면 기준으로 바꿔 쓴다
	if mv.Magnitude < 0.05 and humanoid and hrp and mode ~= "none" and mode ~= "slide" then
		local md = humanoid.MoveDirection
		if md.Magnitude > 0.05 then
			local inward: Vector3
			if mode == "trunk" then
				inward = -flat(hrp.Position).Unit
			else
				inward = Geometry.Vines[vineIndex].mount
			end
			local right = inward:Cross(Vector3.yAxis)
			mv = Vector3.new(md:Dot(right), 0, -md:Dot(inward))
			ClimbController.state.inputSrc = "md"
		end
	end
	local vert = -mv.Z + (if hold.up then 1 else 0) - (if hold.down then 1 else 0)
	return math.clamp(vert, -1, 1), math.clamp(mv.X, -1, 1)
end

local function climbSpeed(): number
	return player:GetAttribute("ClimbSpeed") or C.BaseSpeed
end

local function setGroup(name: string)
	if not character then
		return
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = name
		end
	end
end

local function loadTrack(folderName: string): AnimationTrack?
	if not character or not humanoid then
		return nil
	end
	local animate = character:FindFirstChild("Animate")
	local holder = animate and animate:FindFirstChild(folderName)
	local anim = holder and holder:FindFirstChildOfClass("Animation")
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not anim or not animator then
		return nil
	end
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = true
		return track
	end
	return nil
end

local function setTarget(cf: CFrame)
	if alignPos and alignOri then
		alignPos.Position = cf.Position
		alignOri.CFrame = cf.Rotation
	end
end

local function setMode(newMode: string, index: number?)
	if not humanoid or not hrp or not alignPos or not alignOri then
		return
	end
	local prev = mode
	mode = newMode
	ClimbController.state.mode = newMode
	if newMode ~= "none" then
		alignPos.Enabled = true
		alignOri.Enabled = true
		humanoid.PlatformStand = true
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		setGroup(CLIMB_GROUP)
		inAir = false
		if newMode == "slide" then
			if climbTrack then
				climbTrack:Stop(0.1)
			end
			if sitTrack then
				sitTrack:Play(0.1)
			end
		else
			if sitTrack then
				sitTrack:Stop(0.1)
			end
			if climbTrack and not climbTrack.IsPlaying then
				climbTrack:Play(0.1)
			end
		end
	else
		alignPos.Enabled = false
		alignOri.Enabled = false
		humanoid.PlatformStand = false
		setGroup(NORMAL_GROUP)
		if climbTrack then
			climbTrack:Stop(0.15)
		end
		if sitTrack then
			sitTrack:Stop(0.15)
		end
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		grabCooldown = os.clock() + 0.35
	end
	if prev ~= newMode or index then
		Action:FireServer("ClimbMode", { mode = newMode, index = index })
	end
end

-- 서 있는 자리로 내려놓기
local function standAt(pos: Vector3, look: Vector3, vel: Vector3?)
	if not hrp then
		return
	end
	setMode("none", nil)
	local l = flat(look)
	if l.Magnitude < 0.01 then
		l = Vector3.zAxis
	end
	hrp.CFrame = CFrame.lookAt(pos, pos + l.Unit)
	hrp.AssemblyLinearVelocity = vel or Vector3.zero
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.Landed)
	end
end

local function attachTrunk(angle: number, y: number)
	trunkAngle, trunkY = angle, y
	setMode("trunk", nil)
	setTarget(Geometry.trunkClimbCFrame(trunkAngle, trunkY))
end

local function attachVine(i: number, y: number)
	local v = Geometry.Vines[i]
	vineIndex = i
	vineY = math.clamp(y, v.bottom.Y + feetOff, v.top.Y - 1.5)
	setMode("vine", i)
end

local function attachSlide(i: number)
	slideIndex, slideS = i, 0
	setMode("slide", i)
end

function ClimbController.letGo()
	if hrp and (mode == "trunk" or mode == "vine") then
		local out = if mode == "trunk" then flat(hrp.Position).Unit else -Geometry.Vines[vineIndex].mount
		setMode("none", nil)
		hrp.AssemblyLinearVelocity = out * 10 + Vector3.new(0, 8, 0)
	end
end

function ClimbController.mode(): string
	return mode
end

---------------------------------------------------------------------------
-- 모드별 매 프레임 갱신
---------------------------------------------------------------------------
local function updateTrunk(dt: number, vert: number, side: number)
	local speed = climbSpeed()
	local prevY = trunkY
	local vy = if vert > 0 then vert * speed else vert * speed * C.DownMult
	trunkY += vy * dt
	local r = R + C.SurfaceOffset
	trunkAngle -= math.deg(side * speed * C.SideMult * dt / r)

	local S = Config.Sprout
	local onSproutAngle = Geometry.sproutAt(trunkAngle) ~= nil
	-- 위로: 머리가 발판 밑면에 닿으면 발판 위로 올라선다
	if vy > 0 then
		if onSproutAngle and prevY < S.Y and trunkY + HEAD >= S.Y - Config.DeckThickness then
			local pos = Geometry.polar(trunkAngle, r + 4, S.Y + feetOff + 0.2)
			standAt(pos, flat(pos), nil)
			return
		end
		for _, f in Config.Floors do
			local bottom = f.Y - Config.DeckThickness
			if prevY < f.Y and trunkY + HEAD >= bottom then
				local pos = Geometry.polar(trunkAngle, r + 4, f.Y + feetOff + 0.2)
				standAt(pos, flat(pos), nil)
				return
			end
		end
		trunkY = math.min(trunkY, Config.TrunkHeight - HEAD)
	end
	-- 아래로: 발이 발판·지면에 닿으면 선다
	if vy < 0 then
		local feet = trunkY - feetOff
		if feet <= 0.3 then
			local pos = Geometry.polar(trunkAngle, r + 1.5, feetOff + 0.3)
			standAt(pos, -flat(pos), nil)
			return
		end
		if onSproutAngle and prevY - feetOff >= S.Y - 0.5 and feet <= S.Y + 0.2 then
			local pos = Geometry.polar(trunkAngle, r + 1.5, S.Y + feetOff + 0.2)
			standAt(pos, -flat(pos), nil)
			return
		end
		for _, f in Config.Floors do
			if prevY - feetOff >= f.Y - 0.5 and feet <= f.Y + 0.2 then
				local pos = Geometry.polar(trunkAngle, r + 1.5, f.Y + feetOff + 0.2)
				standAt(pos, -flat(pos), nil)
				return
			end
		end
	end
	setTarget(Geometry.trunkClimbCFrame(trunkAngle, trunkY))
end

local function vineCFrame(v, y: number): CFrame
	local p = flat(v.bottom) - v.mount * 1.3 + Vector3.new(0, y, 0)
	return CFrame.lookAt(p, p + v.mount)
end

local function updateVine(dt: number, vert: number)
	local v = Geometry.Vines[vineIndex]
	local speed = climbSpeed()
	local vy = if vert > 0 then vert * speed else vert * speed * C.DownMult
	vineY += vy * dt
	if vy > 0 and vineY >= v.top.Y - 1 then
		local pos = flat(v.top) + v.mount * 5 + Vector3.new(0, v.top.Y + feetOff + 0.2, 0)
		standAt(pos, v.mount, nil)
		return
	end
	if vy < 0 and vineY - feetOff <= v.bottom.Y + 0.2 then
		local pos = flat(v.bottom) - v.mount * 1.3 + Vector3.new(0, v.bottom.Y + feetOff + 0.2, 0)
		standAt(pos, v.mount, nil)
		return
	end
	setTarget(vineCFrame(v, vineY))
end

local function updateSlide(dt: number)
	local sl = Geometry.Slides[slideIndex]
	slideS += Config.Slide.Speed * dt
	local pos, tan = Geometry.sampleSlide(sl, slideS)
	if slideS >= sl.length then
		slideCooldown = os.clock() + 2
		standAt(pos + Vector3.new(0, feetOff + 0.3, 0), tan, flat(tan).Unit * Config.Slide.ExitSpeed)
		return
	end
	local body = pos + Vector3.new(0, 2.2, 0)
	setTarget(CFrame.lookAt(body, body + tan))
end

-- 붙잡기 판정 (모드 none일 때)
local function tryGrab(dt: number, vert: number)
	if not hrp or not humanoid then
		return
	end
	local now = os.clock()
	local pos = hrp.Position
	local vel = hrp.AssemblyLinearVelocity
	local falling = humanoid.FloorMaterial == Enum.Material.Air and vel.Y < -8
	local onFloor = Geometry.floorAt(pos)
	local st = ClimbController.state
	st.nearTrunk, st.nearVine, st.nearSlide = false, false, false

	-- 미끄럼틀 입구 (가지 끝)
	if now >= slideCooldown then
		for i, sl in Geometry.Slides do
			local start = sl.points[1]
			local d = (flat(pos) - flat(start)).Magnitude
			if d < 12 and math.abs(pos.Y - feetOff - start.Y) < 5 then
				st.nearSlide = true
				if d < 6 then
					attachSlide(i)
					return
				end
			end
		end
	end

	if now < grabCooldown then
		return
	end

	-- 덩굴
	local anyVine = false
	for i, v in Geometry.Vines do
		local d = (flat(pos) - flat(v.bottom)).Magnitude
		local inRange = pos.Y >= v.bottom.Y - 1 and pos.Y <= v.top.Y + 6
		if not inRange then
			continue
		end
		-- 발판 위에서 덩굴 쪽 가장자리로 와서 ⬇: 덩굴 꼭대기를 잡고 내려간다
		local onTopDeck = onFloor ~= nil and onFloor > 0 and math.abs(pos.Y - feetOff - v.top.Y) < 2
		if onTopDeck and d <= 6.5 then
			st.nearVine = true
			if hold.down then
				attachVine(i, v.top.Y - 3.5)
				return
			end
		elseif d <= C.VineGrabDistance then
			st.nearVine = true
			anyVine = true
			-- 덩굴 쪽으로 밀면 잡는다 (오르기 버튼 없음). 떨어지다 스치면 자동으로 잡는다.
			local to = flat(v.bottom) - flat(pos)
			local md = humanoid.MoveDirection
			local pushing = md.Magnitude > 0.5 and (to.Magnitude < 0.5 or md.Unit:Dot(to.Unit) > 0.5)
			if pushing then
				vinePush += dt
			end
			if (pushing and vinePush >= C.AutoAttachPushSeconds) or hold.down or (falling and d <= C.VineAutoGrabWhileFalling) then
				vinePush = 0
				attachVine(i, pos.Y)
				return
			end
		end
	end

	if not anyVine then
		vinePush = 0
	end

	-- 기둥
	local fd = flat(pos).Magnitude
	st.trunkGap = fd - R
	if fd <= R + C.AttachDistance + 2 then
		st.nearTrunk = true
		local angle = Geometry.angleOf(pos)
		-- 발판 위 기둥 옆에서 ⬇: 발판 밑으로 내려가 기둥을 타고 내려간다
		if onFloor and onFloor > 0 and hold.down then
			local f = Config.Floors[onFloor]
			attachTrunk(angle, f.Y - Config.DeckThickness - HEAD - 0.5)
			return
		end
		if hold.down and Geometry.onSprout(pos, feetOff) then
			attachTrunk(angle, Config.Sprout.Y - Config.DeckThickness - HEAD - 0.5)
			return
		end
		if fd <= R + C.AttachDistance then
			-- 기둥 쪽으로 밀고 있으면 잠깐 뒤 자동으로 붙는다
			local inward = -flat(pos).Unit
			local md = humanoid.MoveDirection
			if md.Magnitude > 0.5 and md.Unit:Dot(inward) > 0.6 then
				pushTime += dt
				st.pushTime = pushTime
				if pushTime >= C.AutoAttachPushSeconds then
					pushTime = 0
					attachTrunk(angle, math.max(pos.Y, feetOff + 0.5))
					return
				end
			else
				pushTime = 0
			end
		end
	else
		pushTime = 0
	end
end

---------------------------------------------------------------------------
-- 낙하: 운반 중 최고 낙하 속도 제한 + 떨어진 높이 측정 (HUD 경고용, 판정은 서버)
---------------------------------------------------------------------------
local function updateFall()
	if not hrp or not humanoid then
		return
	end
	local st = ClimbController.state
	if mode ~= "none" or humanoid.FloorMaterial ~= Enum.Material.Air then
		inAir = false
		st.drop = 0
	else
		local y = hrp.Position.Y
		if not inAir then
			inAir = true
			airMaxY = y
		end
		airMaxY = math.max(airMaxY, y)
		st.drop = airMaxY - y
		if player:GetAttribute("Carrying") then
			local cap = if (player:GetAttribute("Successes") or 0) == 0 then Config.Fall.Tutorial.FallSpeedCap else Config.Fall.CarryFallSpeedCap
			local v = hrp.AssemblyLinearVelocity
			if v.Y < -cap then
				hrp.AssemblyLinearVelocity = Vector3.new(v.X, -cap, v.Z)
			end
		end
	end
end

local function step(dt: number)
	if not hrp or not humanoid or humanoid.Health <= 0 then
		return
	end
	local vert, side = moveInput()
	ClimbController.state.vertical = vert
	if math.abs(vert) > 0.05 then
		lastVertical = vert
	end
	if mode == "trunk" then
		updateTrunk(dt, vert, side)
	elseif mode == "vine" then
		updateVine(dt, vert)
	elseif mode == "slide" then
		updateSlide(dt)
	else
		tryGrab(dt, vert)
	end
	updateFall()
	ClimbController.state.height = hrp.Position.Y - feetOff

	-- 등반 애니메이션: 움직일 때만 재생, 멈추면 그 자세로 매달림
	if climbTrack and (mode == "trunk" or mode == "vine") then
		local moving = math.abs(vert) > 0.05 or (mode == "trunk" and math.abs(side) > 0.05)
		climbTrack:AdjustSpeed(if moving then math.clamp(climbSpeed() / C.BaseSpeed, 0.8, 3) else 0)
	end
end

---------------------------------------------------------------------------
-- 카메라: 등반 중엔 기둥 바깥에서 몸을 보며, 오를 땐 위를 내려갈 땐 아래를 본다.
---------------------------------------------------------------------------
local function cameraStep(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if mode == "none" or not hrp then
		if cam.CameraType == Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Custom
			if humanoid then
				cam.CameraSubject = humanoid
			end
		end
		camCF = nil
		return
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local pos = hrp.Position
	local up = Vector3.yAxis
	local want: CFrame
	if mode == "slide" then
		local _, tan = Geometry.sampleSlide(Geometry.Slides[slideIndex], slideS)
		local f = flat(tan)
		f = if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis
		want = CFrame.lookAt(pos - f * CAM.SlideBack + up * CAM.SlideUp, pos + tan * 10)
	else
		local out = if mode == "trunk" then flat(pos).Unit else -Geometry.Vines[vineIndex].mount
		local targetAhead = if lastVertical > 0 then CAM.LookAhead else -CAM.LookAhead * 1.6
		lookAhead += (targetAhead - lookAhead) * math.min(1, dt * 2)
		-- 내려갈 땐 카메라를 조금 더 높이 올려 발 아래를 내려다본다
		local camUp = CAM.ClimbHeight + (if lookAhead < 0 then 4 else 0)
		want = CFrame.lookAt(pos + out * CAM.ClimbDistance + up * camUp, pos + up * lookAhead)
	end
	camCF = if camCF then camCF:Lerp(want, math.min(1, dt * CAM.Smooth)) else cam.CFrame:Lerp(want, 0.35)
	cam.CFrame = camCF :: CFrame
end

---------------------------------------------------------------------------
local function onCharacter(ch: Model)
	character = ch
	mode = "none"
	ClimbController.state.mode = "none"
	humanoid = ch:WaitForChild("Humanoid", 10) :: Humanoid?
	hrp = ch:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not humanoid or not hrp then
		return
	end
	feetOff = if humanoid.RigType == Enum.HumanoidRigType.R6 then 3 else humanoid.HipHeight + hrp.Size.Y / 2
	local a = Instance.new("Attachment")
	a.Name = "WTClimbAttachment"
	a.Parent = hrp
	local ap = Instance.new("AlignPosition")
	ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = a
	ap.RigidityEnabled = true
	ap.Enabled = false
	ap.Parent = hrp
	alignPos = ap
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = a
	ao.RigidityEnabled = true
	ao.Enabled = false
	ao.Parent = hrp
	alignOri = ao
	task.defer(function()
		if character == ch then
			climbTrack = loadTrack("climb")
			sitTrack = loadTrack("sit")
		end
	end)
	humanoid.Died:Connect(function()
		if character == ch then
			mode = "none"
			ClimbController.state.mode = "none"
		end
	end)
end

function ClimbController.init()
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	UserInputService.JumpRequest:Connect(function()
		ClimbController.letGo()
	end)
	-- 키보드 시험용: F = ⬇ 내려가기 버튼 (발판에서 기둥·덩굴로 내려갈 때). 오르기는 W(앞으로) (휴대폰 버튼과 같은 동작)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.F then
			hold.down = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.F then
			hold.down = false
		end
	end)
	RunService.Heartbeat:Connect(step)
	RunService:BindToRenderStep("WTClimbCamera", Enum.RenderPriority.Camera.Value + 1, cameraStep)
end

return ClimbController
