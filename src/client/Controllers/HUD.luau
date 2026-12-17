-- 화면 UI: 나무 개수, 알림 배너, 도움말
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local HUD = {}

local KIND_COLORS = {
	info = Color3.fromRGB(40, 40, 40),
	warn = Color3.fromRGB(150, 110, 20),
	danger = Color3.fromRGB(170, 40, 40),
	good = Color3.fromRGB(40, 130, 60),
}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function textLabel(parent: Instance, props): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	local target: any = label
	for key, value in props do
		target[key] = value
	end
	label.Parent = parent
	return label
end

function HUD.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "HUD"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- 나무 개수 (왼쪽 위)
	local woodBox = Instance.new("Frame")
	woodBox.Size = UDim2.fromOffset(190, 44)
	woodBox.Position = UDim2.fromOffset(12, 12)
	woodBox.BackgroundColor3 = Color3.new(0, 0, 0)
	woodBox.BackgroundTransparency = 0.35
	woodBox.Parent = gui
	corner(woodBox, 10)

	local woodText = textLabel(woodBox, {
		Size = UDim2.new(1, -16, 1, -10),
		Position = UDim2.fromOffset(8, 5),
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	local function refreshWood()
		local wood = player:GetAttribute("Wood") or 0
		local max = player:GetAttribute("MaxWood") or 0
		woodText.Text = ("🪵 나무  %d / %d"):format(wood, max)
	end
	player:GetAttributeChangedSignal("Wood"):Connect(refreshWood)
	player:GetAttributeChangedSignal("MaxWood"):Connect(refreshWood)
	refreshWood()

	-- 버전 표시 (왼쪽 위, 나무 아래)
	textLabel(gui, {
		Size = UDim2.fromOffset(190, 18),
		Position = UDim2.fromOffset(12, 60),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = 0.4,
		Text = GameConfig.Version,
	})

	-- 알림 배너 (가운데 위)
	local banner = textLabel(gui, {
		Size = UDim2.new(0.6, 0, 0, 46),
		Position = UDim2.new(0.2, 0, 0, 80),
		BackgroundTransparency = 0.15,
		Visible = false,
	})
	corner(banner, 10)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = banner

	local token = 0
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local notify = remotes:WaitForChild("Notify") :: RemoteEvent
	notify.OnClientEvent:Connect(function(text: string, kind: string)
		token += 1
		local mine = token
		banner.Text = text
		banner.BackgroundColor3 = KIND_COLORS[kind] or KIND_COLORS.info
		banner.Visible = true
		task.delay(3.5, function()
			if token == mine then
				banner.Visible = false
			end
		end)
	end)

	-- 도움말 (아래 가운데)
	textLabel(gui, {
		Size = UDim2.new(0.7, 0, 0, 22),
		Position = UDim2.new(0.15, 0, 1, -30),
		TextTransparency = 0.25,
		Text = "나무를 베고 → 상자에 넣고 → 벽을 세워라. 원숭이가 박수 3번 치면 습격!",
	})
end

return HUD
