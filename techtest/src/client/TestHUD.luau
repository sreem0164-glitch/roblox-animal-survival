-- 기술 시험 HUD
--  - 오르기는 버튼 없이: 기둥·덩굴 앞에서 앞으로 밀면 붙고, 앞으로 = 위 / 뒤로 = 아래, 손 떼면 매달림
--  - 휴대폰 버튼: ⬇ 내려가기(발판에서 기둥·덩굴로 내려갈 때, 누르고 있기) / 🍌 / ✋ 놓기
--  - 원숭이 상태: 초록 안정 / 노랑 불안 / 빨강 위험, 발버둥 막대, 그물 구조 남은 횟수
--  - 떨어지는 중 경고 + 가까운 덩굴·잎 그물 강조
--  - 디버그 패널: 등반 속도 비교(9/20/35/50/65), 순간이동, 튜토리얼 초기화
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("WTShared")
local Config = require(Shared:WaitForChild("WTConfig"))
local Geometry = require(Shared:WaitForChild("Geometry"))
local remotes = ReplicatedStorage:WaitForChild("WTRemotes")
local Action = remotes:WaitForChild("Action") :: RemoteEvent
local Notify = remotes:WaitForChild("Notify") :: RemoteEvent
local Fx = remotes:WaitForChild("Fx") :: RemoteEvent

local ClimbController = require(script.Parent.ClimbController)
local Feedback = require(script.Parent.Feedback)

local player = Players.LocalPlayer
local TestHUD = {}

local GREEN = Color3.fromRGB(90, 210, 90)
local YELLOW = Color3.fromRGB(250, 200, 50)
local RED = Color3.fromRGB(240, 70, 60)

local gui: ScreenGui

local function corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = parent
end

local function label(parent: Instance, size: UDim2, pos: UDim2, text: string?): TextLabel
	local t = Instance.new("TextLabel")
	t.Size = size
	t.Position = pos
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.3
	t.Text = text or ""
	t.Parent = parent
	return t
end

-- 누르고 있는 동안 true인 버튼 (터치가 버튼 밖으로 벗어나도 손을 뗄 때 정확히 해제)
local function holdButton(text: string, size: number, pos: UDim2, color: Color3, onChange: (boolean) -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(size, size)
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = pos
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.15
	b.AutoButtonColor = false
	b.Font = Enum.Font.GothamBlack
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.Parent = gui
	corner(b, size // 2)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.4
	stroke.Parent = b
	local active: InputObject? = nil
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			active = input
			b.BackgroundTransparency = 0
			b.Size = UDim2.fromOffset(size * 0.92, size * 0.92)
			onChange(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if active and (input == active or (input.UserInputType == Enum.UserInputType.MouseButton1 and active.UserInputType == Enum.UserInputType.MouseButton1)) then
			active = nil
			b.BackgroundTransparency = 0.15
			b.Size = UDim2.fromOffset(size, size)
			onChange(false)
		end
	end)
	return b
end

local function smallButton(parent: Instance, text: string, w: number, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(w, 30)
	b.BackgroundColor3 = Color3.fromRGB(40, 50, 60)
	b.BackgroundTransparency = 0.2
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.Parent = parent
	corner(b, 6)
	b.Activated:Connect(onClick)
	return b
end

---------------------------------------------------------------------------
-- 알림
---------------------------------------------------------------------------
local toastHolder: Frame
local function toast(text: string, kind: string?)
	local colors = { good = GREEN, warn = YELLOW, fail = RED, info = Color3.fromRGB(80, 140, 230) }
	local f = Instance.new("TextLabel")
	f.Size = UDim2.new(1, 0, 0, 34)
	f.BackgroundColor3 = colors[kind or "info"] or colors.info
	f.BackgroundTransparency = 0.15
	f.Font = Enum.Font.GothamBold
	f.TextScaled = true
	f.TextColor3 = Color3.new(1, 1, 1)
	f.TextStrokeTransparency = 0.5
	f.Text = text
	f.Parent = toastHolder
	corner(f, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = f
	task.delay(3.5, function()
		TweenService:Create(f, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.45)
		f:Destroy()
	end)
	local list = toastHolder:GetChildren()
	local count = 0
	for _, c in list do
		if c:IsA("TextLabel") then
			count += 1
		end
	end
	if count > 4 then
		for _, c in list do
			if c:IsA("TextLabel") and c ~= f then
				c:Destroy()
				break
			end
		end
	end
end

local bigText: TextLabel
local function bigResult(text: string, color: Color3)
	bigText.Text = text
	bigText.TextColor3 = color
	bigText.Visible = true
	bigText.TextTransparency = 0
	task.delay(2.6, function()
		if bigText.Text == text then
			bigText.Visible = false
		end
	end)
end

---------------------------------------------------------------------------
-- 덩굴·그물 강조 (운반 중 떨어질 때)
---------------------------------------------------------------------------
local highlights: { Highlight } = {}
local function setRescueHighlights(on: boolean, near: Vector3?)
	for _, h in highlights do
		h:Destroy()
	end
	table.clear(highlights)
	if not on or not near then
		return
	end
	local root = Workspace:FindFirstChild("WorldTree")
	if not root then
		return
	end
	local cands = {}
	for _, folderName in { "Vines", "Nets" } do
		local f = root:FindFirstChild(folderName)
		if f then
			for _, p in f:GetChildren() do
				if p:IsA("BasePart") and (p:GetAttribute("VineIndex") or p:GetAttribute("LeafNet")) then
					local d = (p.Position - near).Magnitude
					if d < 160 then
						table.insert(cands, { p = p, d = d })
					end
				end
			end
		end
	end
	table.sort(cands, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(6, #cands) do
		local h = Instance.new("Highlight")
		h.Adornee = cands[i].p
		h.FillColor = Color3.fromRGB(120, 255, 120)
		h.FillTransparency = 0.4
		h.OutlineColor = Color3.new(1, 1, 1)
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.Parent = cands[i].p
		table.insert(highlights, h)
	end
end

---------------------------------------------------------------------------
function TestHUD.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "WT_HUD"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- 상단 정보
	local info = label(gui, UDim2.new(0.7, 0, 0, 44), UDim2.new(0.15, 0, 0, 4), "")
	info.TextXAlignment = Enum.TextXAlignment.Center
	local hint = label(gui, UDim2.new(0.7, 0, 0, 26), UDim2.new(0.15, 0, 0, 30), "")
	hint.TextColor3 = Color3.fromRGB(255, 250, 200)

	toastHolder = Instance.new("Frame")
	toastHolder.Size = UDim2.new(0.6, 0, 0, 200)
	toastHolder.Position = UDim2.new(0.2, 0, 0, 62)
	toastHolder.BackgroundTransparency = 1
	toastHolder.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = toastHolder

	bigText = label(gui, UDim2.new(0.8, 0, 0, 70), UDim2.new(0.1, 0, 0.35, 0), "")
	bigText.Font = Enum.Font.GothamBlack
	bigText.Visible = false

	-- 원숭이 상태 패널 (화면 왼쪽 가운데)
	local mood = Instance.new("Frame")
	mood.Size = UDim2.fromOffset(190, 92)
	mood.Position = UDim2.new(0, 10, 0.32, 0)
	mood.BackgroundColor3 = Color3.fromRGB(20, 30, 25)
	mood.BackgroundTransparency = 0.25
	mood.Visible = false
	mood.Parent = gui
	corner(mood, 12)
	local moodStroke = Instance.new("UIStroke")
	moodStroke.Thickness = 4
	moodStroke.Parent = mood
	local moodFace = label(mood, UDim2.fromOffset(56, 56), UDim2.fromOffset(6, 4), "😊")
	local moodText = label(mood, UDim2.new(1, -70, 0, 24), UDim2.fromOffset(66, 6), "")
	moodText.TextXAlignment = Enum.TextXAlignment.Left
	local netText = label(mood, UDim2.new(1, -70, 0, 20), UDim2.fromOffset(66, 34), "")
	netText.TextXAlignment = Enum.TextXAlignment.Left
	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(1, -16, 0, 14)
	barBack.Position = UDim2.fromOffset(8, 68)
	barBack.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
	barBack.Parent = mood
	corner(barBack, 7)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = GREEN
	bar.Parent = barBack
	corner(bar, 7)

	-- 낙하 경고 (화면 가운데 위)
	local fallWarn = label(gui, UDim2.new(0.6, 0, 0, 40), UDim2.new(0.2, 0, 0.2, 0), "")
	fallWarn.Font = Enum.Font.GothamBlack
	fallWarn.Visible = false

	-- 휴대폰 버튼 (점프 버튼 왼쪽·위)
	local downBtn = holdButton("⬇", 84, UDim2.new(1, -175, 1, -24), Color3.fromRGB(60, 120, 190), function(on)
		ClimbController.setHold("down", on)
	end)
	local bananaBtn = holdButton("🍌", 72, UDim2.new(1, -190, 1, -142), Color3.fromRGB(210, 180, 40), function(on)
		if on then
			Action:FireServer("Banana")
		end
	end)
	local letGoBtn = holdButton("✋", 72, UDim2.new(1, -40, 1, -170), Color3.fromRGB(200, 90, 70), function(on)
		if on then
			ClimbController.letGo()
		end
	end)
	label(downBtn, UDim2.new(1, 0, 0.3, 0), UDim2.fromScale(0, 0.95), "내려가기")
	label(letGoBtn, UDim2.new(1, 0, 0.3, 0), UDim2.fromScale(0, 0.95), "놓기")

	-- 디버그 패널
	local debugToggle = smallButton(gui, "🛠 시험 도구", 120, function() end)
	debugToggle.Position = UDim2.new(0, 10, 0, 70)
	local panel = Instance.new("Frame")
	panel.Size = UDim2.fromOffset(300, 150)
	panel.Position = UDim2.new(0, 10, 0, 104)
	panel.BackgroundColor3 = Color3.fromRGB(15, 20, 25)
	panel.BackgroundTransparency = 0.3
	panel.Visible = false
	panel.Parent = gui
	corner(panel, 8)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(92, 30)
	grid.CellPadding = UDim2.fromOffset(4, 4)
	grid.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.Parent = panel
	debugToggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	for _, v in Config.Climb.SpeedPresets do
		smallButton(panel, "속도 " .. v, 92, function()
			Action:FireServer("SetSpeed", v)
		end)
	end
	for _, t in { { "ground", "→ 내 기지" }, { "trunk", "→ 기둥 앞" }, { "sprout", "→ 새싹 가지" }, { "f1", "→ 1층" }, { "f2", "→ 2층" } } do
		smallButton(panel, t[2], 92, function()
			Action:FireServer("Teleport", t[1])
		end)
	end
	smallButton(panel, "튜토리얼 초기화", 92, function()
		Action:FireServer("ResetTutorial")
	end)

	-- 서버 이벤트
	Notify.OnClientEvent:Connect(function(text, kind)
		if typeof(text) == "string" then
			toast(text, kind)
		end
	end)
	Fx.OnClientEvent:Connect(function(kind, pos, extra)
		if kind == "successScreen" then
			bigResult("🎉 " .. tostring(extra), GREEN)
		elseif kind == "failScreen" then
			bigResult("❌ " .. tostring(extra), RED)
		elseif kind == "telegraph" then
			bigResult("🎯 빨간 원! 옆으로 피해라", YELLOW)
		else
			Feedback.play(kind, pos, extra)
		end
	end)

	-- 매 프레임 표시
	local MODE_NAME = { none = "걷기", trunk = "기둥 등반", vine = "덩굴", slide = "미끄럼틀" }
	local highlightOn = false
	RunService.RenderStepped:Connect(function()
		local st = ClimbController.state
		local h = math.max(0, st.height)
		local floorId = 0
		for _, f in Config.Floors do
			if h >= f.Y - 1 then
				floorId = f.Id
			end
		end
		local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local onSprout = floorId == 0 and myRoot ~= nil and h >= Config.Sprout.Y - 2 and h <= Config.Sprout.Y + 2 and Geometry.sproutAt(Geometry.angleOf(myRoot.Position)) ~= nil
		local speed = player:GetAttribute("ClimbSpeed") or Config.Climb.BaseSpeed
		info.Text = ("높이 %d · %s · %s · 등반속도 %d · 성공 %d · 서버이상기록 %d%s"):format(
			math.floor(h),
			if floorId == 0 then (if onSprout then Config.Sprout.Name else "지상") else Config.Floors[floorId].Name,
			MODE_NAME[st.mode] or st.mode,
			speed,
			player:GetAttribute("Successes") or 0,
			player:GetAttribute("SpeedFlags") or 0,
			if player:GetAttribute("Tutorial") then " · 튜토리얼" else ""
		)
		-- 등반 진단 (문제 찾기용): 기둥까지 거리, 밀기 시간, 입력 경로, 상하 입력
		info.Text ..= ("\n[진단] 기둥거리 %.1f · 밀기 %.2f · 입력 %s · 상하 %.2f"):format(
			st.trunkGap or -1, st.pushTime or 0, st.inputSrc or "?", st.vertical or 0)

		local carrying = player:GetAttribute("Carrying") == true
		local climbing = st.mode == "trunk" or st.mode == "vine"
		letGoBtn.Visible = climbing
		bananaBtn.Visible = carrying

		-- 상황 안내
		if st.mode == "trunk" then
			hint.Text = "앞으로 = 오르기 · 뒤로 = 내려가기 · 좌우 이동 · 손 떼면 매달려 멈춤 · 점프/✋ = 놓기"
		elseif st.mode == "vine" then
			hint.Text = "덩굴: 앞으로 = 위 / 뒤로 = 아래 · 손 떼면 멈춤 · 점프/✋ = 놓기"
		elseif st.mode == "slide" then
			hint.Text = "🛝 미끄럼틀로 탈출 중"
		elseif st.nearVine then
			hint.Text = "덩굴 근처: 덩굴 쪽으로 밀면 잡기 (발판 위에선 ⬇)"
		elseif st.nearTrunk then
			hint.Text = "기둥 쪽으로 밀면 붙어서 오른다 (발판 위에선 ⬇ 로 기둥 타고 내려가기)"
		elseif st.nearSlide then
			hint.Text = "가지 끝으로 가면 미끄럼틀 탑승"
		elseif carrying then
			hint.Text = "🏡 내 기지로! 지상에 내려가면 큰부리새가 포기한다"
		else
			hint.Text = ""
		end

		-- 원숭이 상태
		mood.Visible = carrying
		if carrying then
			local struggle = player:GetAttribute("Struggle") or 0
			local mult = if player:GetAttribute("Tutorial") then Config.Fall.Tutorial.DropMult else 1
			local danger = st.drop >= Config.Fall.StruggleDrop * mult or struggle >= 0.8
			local anxious = st.drop >= Config.Fall.WarnDrop or struggle >= 0.5
			local color = if danger then RED elseif anxious then YELLOW else GREEN
			moodStroke.Color = color
			bar.BackgroundColor3 = color
			bar.Size = UDim2.fromScale(math.clamp(struggle, 0, 1), 1)
			moodFace.Text = if danger then "😱" elseif anxious then "😟" else "😊"
			moodText.Text = if danger then "위험!" elseif anxious then "불안해함" else "안정"
			netText.Text = ("🌿 그물 구조 %d번"):format(player:GetAttribute("NetSaves") or 0)
			-- 서버 원숭이 머리 위 표정도 내 화면에선 즉시 바꿔 보여 준다 (서버 갱신 지연 보완)
			local model = Workspace:FindFirstChild("TestMonkeys") and Workspace.TestMonkeys:FindFirstChild("Carry_" .. player.UserId)
			local bb = model and model:FindFirstChild("Label", true)
			local lbl = bb and bb:FindFirstChildOfClass("TextLabel")
			if lbl then
				lbl.Text = moodFace.Text
			end
		end

		-- 떨어지는 중 경고
		local drop = st.drop
		if carrying and drop >= Config.Fall.WarnDrop then
			fallWarn.Visible = true
			local mult = if player:GetAttribute("Tutorial") then Config.Fall.Tutorial.DropMult else 1
			if drop >= Config.Fall.EscapeDrop * mult then
				fallWarn.Text = ("😱 %d 낙하! 원숭이가 놓칠 높이 — 빛나는 덩굴·그물로!"):format(math.floor(drop))
				fallWarn.TextColor3 = RED
			elseif drop >= Config.Fall.StruggleDrop * mult then
				fallWarn.Text = ("⚠ %d 낙하! 덩굴·그물을 잡아라"):format(math.floor(drop))
				fallWarn.TextColor3 = RED
			else
				fallWarn.Text = ("떨어지는 중 %d"):format(math.floor(drop))
				fallWarn.TextColor3 = YELLOW
			end
			if not highlightOn then
				highlightOn = true
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				setRescueHighlights(true, hrp and hrp.Position)
			end
		else
			fallWarn.Visible = false
			if highlightOn then
				highlightOn = false
				setRescueHighlights(false, nil)
			end
		end
	end)

	-- 첫 접속 안내
	task.delay(2, function()
		toast("세계수 기술 시험: 기둥 앞에서 앞으로 밀면 오른다. 먼저 🌱 새싹 가지(약 4초)에서 첫 원숭이를 데려와 보자!", "info")
		toast(("덩굴 %d개 · 미끄럼틀 %d개 · 잎 그물 %d개 · 키보드: W=오르기 S=내려가기 F=발판에서 내려가기 Space=놓기"):format(#Geometry.Vines, #Geometry.Slides, #Geometry.Nets), "info")
	end)
end

return TestHUD
