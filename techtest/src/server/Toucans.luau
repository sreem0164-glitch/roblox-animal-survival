-- 시험용 큰부리새 (1층 수호자)
-- 설계 검토 5번 반영:
--  - 운반자마다 전담 추격: 대장 1 + 새끼 2 = 최대 3마리 (무한 복제 방지)
--  - 3마리 모두 바쁘면 대기열 → 먼저 끝난 새가 맡는다 (한 명이 유인해도 다른 사람이 무사하지 않음)
--  - 각 새는 자기 대상만 잡을 수 있다 (남의 수호자 공격으로 억울한 실패 없음)
-- 공격: 대상 위치를 잠그고 빨간 원으로 예고 → 급강하. 예고 시간 안에 원 밖으로 움직이면 피한다.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").WTShared
local Config = require(Shared.WTConfig)
local Geometry = require(Shared.Geometry)

local Build = require(script.Parent.Util.Build)
local GuardianModel = require(script.Parent.Models.GuardianModel)
local Remotes = require(script.Parent.Remotes)

local Toucans = {}

local T = Config.Toucan
local FLOOR = Config.Floors[1]

local hooks = {
	isCarryingFloor1 = function(_p: Player): boolean
		return false
	end,
	onCatch = function(_p: Player) end,
}
function Toucans.setHooks(h)
	for k, v in h do
		hooks[k] = v
	end
end

local birds = {}
local queue: { Player } = {}

local function setState(b, state: string)
	b.state = state
	b.stateAt = os.clock()
	b.model:SetAttribute("State", state)
	b.model:SetAttribute("TargetId", if b.target then b.target.UserId else 0)
	local icon = ({ sleep = "💤", wake = "❗", chase = "😠", telegraph = "🎯", dive = "💥", recover = "😠", back = "😤" })[state] or ""
	b.parts.Status.Text = icon
	b.parts.Label.Text = ("%s%s [%s]"):format(b.name, if b.target then " → " .. b.target.DisplayName else "", state)
	GuardianModel.setSleeping(b.parts, state == "sleep")
end

local function place(b, pos: Vector3, look: Vector3?)
	b.pos = pos
	if look and look.Magnitude > 0.01 then
		b.look = Vector3.new(look.X, 0, look.Z).Unit
	end
	b.model:PivotTo(CFrame.lookAt(pos, pos + b.look))
end

local function moveToward(b, target: Vector3, speed: number, dt: number)
	local to = target - b.pos
	local d = to.Magnitude
	if d < 0.05 then
		return true
	end
	local step = math.min(d, speed * dt)
	place(b, b.pos + to.Unit * step, to)
	return step >= d
end

local function clearTelegraph(b)
	if b.ball then
		b.ball:Destroy()
		b.ball = nil
	end
end

local function assign(b, player: Player)
	b.target = player
	b.wakeFrom = b.pos
	setState(b, "wake")
	b.chaseStart = os.clock() + T.WakeSeconds
	b.nextAttack = os.clock() + T.WakeSeconds + 1.2
	player:SetAttribute("Chased", true)
	Remotes.fx("wake", b.pos + Vector3.new(0, 4, 0), b.name)
	Remotes.notify(player, ("⚠ %s이(가) 깨어났다! 빨간 원이 보이면 움직여서 피해라"):format(b.name), "warn")
end

local function freeBird()
	for _, b in birds do
		if b.state == "sleep" or b.state == "back" then
			return b
		end
	end
	return nil
end

function Toucans.alert(player: Player)
	for _, b in birds do
		if b.target == player then
			return
		end
	end
	local b = freeBird()
	if b then
		assign(b, player)
	elseif not table.find(queue, player) then
		table.insert(queue, player)
		Remotes.notify(player, "큰부리새들이 바쁘다… 곧 누군가 쫓아온다!", "warn")
	end
end

local function release(b, escaped: boolean)
	local p = b.target
	clearTelegraph(b)
	b.target = nil
	if p and p.Parent == Players then
		p:SetAttribute("Chased", false)
		if escaped and hooks.isCarryingFloor1(p) then
			Remotes.notify(p, ("💨 %s을(를) 따돌렸다!"):format(b.name), "good")
		end
	end
	setState(b, "back")
	-- 대기 중인 운반자 배정
	while #queue > 0 do
		local q = table.remove(queue, 1)
		if q.Parent == Players and hooks.isCarryingFloor1(q) then
			assign(b, q)
			return
		end
	end
end

local function tickBird(b, dt: number, t: number)
	local now = os.clock()
	GuardianModel.animate(b.parts, t, if b.state == "sleep" then 0 else 1)
	if b.state == "sleep" then
		return
	end
	if b.state == "back" then
		if moveToward(b, b.home, T.FlySpeed * 0.7, dt) then
			place(b, b.home, b.homeLook)
			setState(b, "sleep")
		end
		return
	end
	local p = b.target
	local root = p and Build.aliveRoot(p)
	if not p or not root or not hooks.isCarryingFloor1(p) then
		release(b, false)
		return
	end
	local tp = root.Position
	-- 지상에 내려가면 포기 (지상은 안전지대)
	if tp.Y < Config.GroundMaxY then
		release(b, true)
		return
	end
	if now - b.chaseStart > T.ChaseMaxSeconds then
		release(b, true)
		return
	end

	if b.state == "wake" then
		local hop = math.abs(math.sin((now - b.stateAt) / T.WakeSeconds * math.pi * 2)) * 2
		place(b, b.wakeFrom + Vector3.new(0, hop, 0), tp - b.pos)
		if now - b.stateAt >= T.WakeSeconds then
			setState(b, "chase")
		end
	elseif b.state == "chase" then
		local side = Build.flat(b.pos - tp)
		side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
		local want = tp + Vector3.new(0, T.FollowHeight, 0) + side * T.FollowBack
		moveToward(b, want, T.FlySpeed, dt)
		if (b.pos - tp).Magnitude <= T.AttackRange and now >= b.nextAttack then
			b.lock = tp
			local ball = Build.part({
				Name = "DiveWarning",
				-- 납작한 원판 (공 모양은 카메라가 안에 들어가 화면이 빨갛게 덮였다)
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.4, T.DiveRadius * 2, T.DiveRadius * 2),
				CFrame = CFrame.new(tp - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(255, 40, 40),
				Material = Enum.Material.Neon,
				Transparency = 0.6,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Parent = b.model.Parent,
			})
			ball:SetAttribute("TargetId", p.UserId)
			b.ball = ball
			setState(b, "telegraph")
			Remotes.fxTo(p, "telegraph", tp, T.TelegraphSeconds)
		end
	elseif b.state == "telegraph" then
		moveToward(b, b.lock + Vector3.new(0, T.FollowHeight + 2, 0), T.FlySpeed, dt)
		if b.ball then
			local k = (now - b.stateAt) / T.TelegraphSeconds
			b.ball.Transparency = 0.6 - 0.3 * k
		end
		if now - b.stateAt >= T.TelegraphSeconds then
			b.diveFrom = b.pos
			setState(b, "dive")
		end
	elseif b.state == "dive" then
		local k = math.min(1, (now - b.stateAt) / T.DiveSeconds)
		place(b, b.diveFrom:Lerp(b.lock, k), b.lock - b.diveFrom)
		if k >= 1 then
			clearTelegraph(b)
			Remotes.fx("dive", b.lock, nil)
			-- 자기 대상만 판정
			if (root.Position - b.lock).Magnitude <= T.DiveRadius then
				local target = p
				release(b, false)
				hooks.onCatch(target)
				return
			end
			setState(b, "recover")
		end
	elseif b.state == "recover" then
		moveToward(b, b.lock + Vector3.new(0, T.FollowHeight, 0), T.FlySpeed, dt)
		if now - b.stateAt >= T.RecoverSeconds then
			b.nextAttack = now + T.AttackInterval
			setState(b, "chase")
		end
	end
end

function Toucans.isChasing(player: Player): boolean
	for _, b in birds do
		if b.target == player then
			return true
		end
	end
	return table.find(queue, player) ~= nil
end

function Toucans.init(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Toucans"
	folder.Parent = parent
	for i = 1, T.Count do
		local scale = T.Scales[i] or 1
		local name = if i == 1 then "대장 큰부리새" else "새끼 큰부리새 " .. (i - 1)
		local model, parts = GuardianModel.build(folder, "Toucan", name, scale)
		model:SetAttribute("Kind", "Toucan")
		model:SetAttribute("DisplayName", name)
		local home = Geometry.polar(T.NestAngle + (i - 2) * 6, T.NestRadius, FLOOR.Y + 2 + scale * 1.5)
		local b = {
			name = name,
			model = model,
			parts = parts,
			home = home,
			homeLook = Geometry.polar(T.NestAngle, 1, 0),
			pos = home,
			look = Geometry.polar(T.NestAngle, 1, 0),
			state = "sleep",
			stateAt = 0,
			target = nil :: Player?,
			chaseStart = 0,
			nextAttack = 0,
		}
		place(b, home, b.homeLook)
		setState(b, "sleep")
		table.insert(birds, b)
	end
	local t = 0
	RunService.Heartbeat:Connect(function(dt)
		t += dt
		for _, b in birds do
			tickBird(b, dt, t)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		local i = table.find(queue, p)
		if i then
			table.remove(queue, i)
		end
	end)
end

return Toucans
