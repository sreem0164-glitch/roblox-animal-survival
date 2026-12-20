-- 화면 UI: 코인·수익·속도·구역, 운반/발버둥 바, 바나나·귀환 버튼(모바일 겸용), 알림, 큰 성공/실패 문구
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local player = Players.LocalPlayer
local HUD = {}
local lastSpeed = 16

local gui: ScreenGui
local refs: { [string]: any } = {}

local KIND_COLOR = {
	info = Color3.fromRGB(40, 40, 50),
	good = Color3.fromRGB(30, 110, 50),
	warn = Color3.fromRGB(150, 100, 20),
	fail = Color3.fromRGB(150, 30, 30),
}

local function corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = parent
end

local function text(parent: Instance, name: string, size: UDim2, pos: UDim2, str: string?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Size = size
	t.Position = pos
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.RichText = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.4
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Text = str or ""
	t.Parent = parent
	return t
end

local function frame(parent: Instance, name: string, size: UDim2, pos: UDim2, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color or Color3.fromRGB(20, 20, 28)
	f.BackgroundTransparency = transparency or 0.25
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function button(parent: Instance, name: string, pos: UDim2, color: Color3, label: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.fromOffset(96, 96)
	b.Position = pos
	b.AnchorPoint = Vector2.new(1, 1)
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextStrokeTransparency = 0.3
	b.RichText = true
	b.Text = label
	b.Parent = parent
	corner(b, 48)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.Parent = b
	return b
end

function HUD.build(onBanana: () -> (), onRecall: () -> ())
	gui = Instance.new("ScreenGui")
	gui.Name = "SAM_HUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- 화면 크기에 맞춰 전체 배율 (휴대폰에서 작게)
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function rescale()
		local cam = Workspace.CurrentCamera
		if cam then
			local v = cam.ViewportSize
			scale.Scale = math.clamp(math.min(v.X / 1100, v.Y / 650), 0.6, 1.2)
		end
	end
	rescale()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end

	-- 왼쪽 위 정보판
	local stats = frame(gui, "Stats", UDim2.fromOffset(250, 150), UDim2.fromOffset(12, 12))
	corner(stats)
	refs.coins = text(stats, "Coins", UDim2.new(1, -16, 0, 34), UDim2.fromOffset(8, 6), "💰 0")
	refs.income = text(stats, "Income", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 42), "")
	refs.speed = text(stats, "Speed", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 68), "")
	refs.zone = text(stats, "Zone", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 96), "")
	refs.save = text(stats, "Save", UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 120), "")
	refs.save.TextColor3 = Color3.fromRGB(255, 190, 120)

	-- 속도 상승 표시
	refs.speedUp = text(gui, "SpeedUp", UDim2.fromOffset(260, 40), UDim2.fromOffset(12, 168), "")
	refs.speedUp.TextColor3 = Color3.fromRGB(120, 255, 140)
	refs.speedUp.TextTransparency = 1

	-- 러닝머신 훈련 중
	refs.training = text(gui, "Training", UDim2.fromOffset(320, 36), UDim2.new(0.5, -160, 0, 70), "")
	refs.training.TextXAlignment = Enum.TextXAlignment.Center
	refs.training.TextColor3 = Color3.fromRGB(120, 255, 140)

	-- 알림 배너
	refs.notify = frame(gui, "Notify", UDim2.fromOffset(560, 46), UDim2.new(0.5, -280, 0, 12), KIND_COLOR.info, 0.15)
	corner(refs.notify)
	refs.notifyText = text(refs.notify, "Text", UDim2.new(1, -20, 1, -8), UDim2.fromOffset(10, 4), "")
	refs.notifyText.TextXAlignment = Enum.TextXAlignment.Center
	refs.notify.Visible = false

	-- 큰 결과 문구 (성공/실패 이유)
	refs.big = text(gui, "Big", UDim2.new(0.8, 0, 0, 70), UDim2.new(0.1, 0, 0.3, 0), "")
	refs.big.TextXAlignment = Enum.TextXAlignment.Center
	refs.big.Visible = false
	refs.bigSub = text(gui, "BigSub", UDim2.new(0.8, 0, 0, 34), UDim2.new(0.1, 0, 0.3, 74), "")
	refs.bigSub.TextXAlignment = Enum.TextXAlignment.Center
	refs.bigSub.Visible = false

	-- 화면 붉은 번쩍임
	refs.flash = frame(gui, "Flash", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.fromRGB(255, 0, 0), 1)
	refs.flash.ZIndex = 0

	-- 운반 패널 (아래 가운데)
	local carry = frame(gui, "Carry", UDim2.fromOffset(380, 92), UDim2.new(0.5, -190, 1, -110))
	corner(carry)
	carry.Visible = false
	refs.carry = carry
	refs.carryText = text(carry, "Monkey", UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 4), "")
	refs.carryText.TextXAlignment = Enum.TextXAlignment.Center
	local barBg = frame(carry, "BarBg", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 50), Color3.fromRGB(50, 50, 60), 0)
	corner(barBg, 8)
	refs.bar = frame(barBg, "Bar", UDim2.fromScale(0, 1), UDim2.fromScale(0, 0), Color3.fromRGB(90, 220, 90), 0)
	corner(refs.bar, 8)
	refs.barText = text(barBg, "Label", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), "발버둥")
	refs.barText.TextXAlignment = Enum.TextXAlignment.Center
	refs.carryHint = text(carry, "Hint", UDim2.new(1, -16, 0, 14), UDim2.fromOffset(8, 75), "기지까지 달려라! 🍌 바나나(Q)로 진정")
	refs.carryHint.TextXAlignment = Enum.TextXAlignment.Center

	-- 귀환 준비 바
	local rbg = frame(gui, "RecallBar", UDim2.fromOffset(260, 18), UDim2.new(0.5, -130, 0.62, 0), Color3.fromRGB(30, 30, 50), 0.2)
	corner(rbg, 8)
	rbg.Visible = false
	refs.recallBarBg = rbg
	refs.recallBar = frame(rbg, "Fill", UDim2.fromScale(0, 1), UDim2.fromScale(0, 0), Color3.fromRGB(110, 170, 255), 0)
	corner(refs.recallBar, 8)

	-- 버튼 (오른쪽 아래, 손가락 크기)
	refs.bananaBtn = button(gui, "Banana", UDim2.new(1, -130, 1, -24), Color3.fromRGB(220, 180, 30), "🍌")
	refs.recallBtn = button(gui, "Recall", UDim2.new(1, -24, 1, -130), Color3.fromRGB(70, 120, 220), "🏠")
	refs.bananaBtn.Activated:Connect(onBanana)
	refs.recallBtn.Activated:Connect(onRecall)

	RunService.RenderStepped:Connect(HUD.update)
	player:GetAttributeChangedSignal("Speed"):Connect(HUD.onSpeedChanged)
	lastSpeed = player:GetAttribute("Speed") or 16
end

local notifyToken = 0
function HUD.notify(str: string, kind: string?)
	notifyToken += 1
	local my = notifyToken
	refs.notify.BackgroundColor3 = KIND_COLOR[kind or "info"] or KIND_COLOR.info
	refs.notifyText.Text = str
	refs.notify.Visible = true
	task.delay(3.5, function()
		if notifyToken == my then
			refs.notify.Visible = false
		end
	end)
end

local bigToken = 0
function HUD.big(title: string, sub: string?, color: Color3)
	bigToken += 1
	local my = bigToken
	refs.big.Text = title
	refs.big.TextColor3 = color
	refs.bigSub.Text = sub or ""
	refs.big.Visible = true
	refs.bigSub.Visible = sub ~= nil
	refs.big.Size = UDim2.new(0.8, 0, 0, 30)
	TweenService:Create(refs.big, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.new(0.8, 0, 0, 70) }):Play()
	task.delay(2.6, function()
		if bigToken == my then
			refs.big.Visible = false
			refs.bigSub.Visible = false
		end
	end)
end

function HUD.flash(color: Color3)
	refs.flash.BackgroundColor3 = color
	refs.flash.BackgroundTransparency = 0.55
	TweenService:Create(refs.flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
end

function HUD.onSpeedChanged()
	local s = player:GetAttribute("Speed") or 16
	if math.floor(s) > math.floor(lastSpeed) then
		refs.speedUp.Text = ("⚡ 야생 속도 UP! %d"):format(math.floor(s))
		refs.speedUp.TextTransparency = 0
		TweenService:Create(refs.speedUp, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1 }):Play()
	end
	lastSpeed = s
end

function HUD.update()
	local a = function(name, default)
		local v = player:GetAttribute(name)
		if v == nil then
			return default
		end
		return v
	end
	refs.coins.Text = "💰 " .. Format.num(a("Coins", 0))
	refs.income.Text = ("+%s/초 · 🏦 미수금 %s · 🐒 %d"):format(Format.num(a("IncomePerSec", 0)), Format.num(a("Bank", 0)), a("MonkeyCount", 0))
	refs.speed.Text = ("⚡ 야생 속도 %.1f <font size='14'>(민첩 %s)</font>"):format(a("Speed", 16), Format.num(a("Agility", 0)))
	refs.zone.Text = ("📍 %s · 현재 %.1f"):format(a("ZoneName", "-"), a("CurrentSpeed", 0))
	refs.save.Text = if a("SaveEnabled", true) then "" else "저장 꺼짐 모드"

	if a("Training", false) then
		refs.training.Text = ("🏃 훈련 중! 초당 민첩 +%s"):format(Format.num(a("TrainGain", 0)))
	else
		refs.training.Text = ""
	end

	local carrying = a("Carrying", false)
	refs.carry.Visible = carrying
	if carrying then
		local s = a("Struggle", 0)
		refs.carryText.Text = ("%s <font size='14'>(%s)</font>"):format(tostring(a("CarryText", "")):gsub("\n", " · "), a("Personality", ""))
		refs.carryText.TextColor3 = a("CarryColor", Color3.new(1, 1, 1))
		refs.bar.Size = UDim2.fromScale(s, 1)
		refs.bar.BackgroundColor3 = Color3.fromRGB(90, 220, 90):Lerp(Color3.fromRGB(240, 60, 60), s)
		refs.barText.Text = if s > 0.7 then "발버둥! 바나나를 줘라!" else ("발버둥 %d%%"):format(math.floor(s * 100))
		if a("Chased", false) then
			refs.carryHint.Text = "😡 수호자가 쫓아온다! 기지까지 달려라"
		else
			refs.carryHint.Text = "기지까지 달려라! 🍌 바나나(Q)로 진정"
		end
	end

	refs.bananaBtn.Text = ("🍌\n%d"):format(a("Bananas", 0))
	refs.bananaBtn.BackgroundTransparency = if carrying then 0 else 0.5

	local now = Workspace:GetServerTimeNow()
	local readyAt = a("RecallReadyAt", 0)
	local chEnd = player:GetAttribute("RecallChannelEnd")
	local blocked = carrying or a("Chased", false)
	if now < readyAt then
		refs.recallBtn.Text = ("🏠\n%d"):format(math.ceil(readyAt - now))
		refs.recallBtn.BackgroundTransparency = 0.5
	else
		refs.recallBtn.Text = "🏠\n귀환"
		refs.recallBtn.BackgroundTransparency = if blocked then 0.5 else 0
	end
	if chEnd then
		refs.recallBarBg.Visible = true
		local total = GameConfig.Recall.ChannelSeconds
		local k = 1 - math.clamp((chEnd - now) / total, 0, 1)
		refs.recallBar.Size = UDim2.fromScale(k, 1)
	else
		refs.recallBarBg.Visible = false
	end
end

return HUD
