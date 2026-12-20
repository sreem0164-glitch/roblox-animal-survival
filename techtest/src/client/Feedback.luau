-- 시험용 간단 연출: 서버 Fx 이벤트 → 로컬 파트·글자 (서버 부하 없음)
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Feedback = {}

local folder = Instance.new("Folder")
folder.Name = "WTClientFx"
folder.Parent = Workspace

local function anchor(pos: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.CFrame = CFrame.new(pos)
	p.Parent = folder
	return p
end

function Feedback.float(pos: Vector3, text: string, color: Color3?, scale: number?)
	local s = scale or 1
	local p = anchor(pos)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(240 * s, 54 * s)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 160
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	t.Text = text
	t.Parent = gui
	TweenService:Create(gui, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(p, 1.3)
end

-- 퍼지는 빛 구슬
function Feedback.ring(pos: Vector3, color: Color3, size: number, life: number?)
	local l = life or 0.5
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.3
	p.Size = Vector3.one * 1
	p.CFrame = CFrame.new(pos)
	p.Parent = folder
	TweenService:Create(p, TweenInfo.new(l, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * size, Transparency = 1 }):Play()
	Debris:AddItem(p, l + 0.1)
end

local KINDS = {
	pickup = function(pos)
		Feedback.ring(pos, Color3.fromRGB(255, 230, 120), 8)
		Feedback.float(pos + Vector3.new(0, 3, 0), "데려가자!", Color3.fromRGB(255, 240, 150))
	end,
	success = function(pos, color)
		Feedback.ring(pos, if typeof(color) == "Color3" then color else Color3.fromRGB(120, 255, 120), 18, 0.8)
		Feedback.float(pos + Vector3.new(0, 4, 0), "도착!", Color3.fromRGB(140, 255, 140), 1.4)
	end,
	fail = function(pos)
		Feedback.ring(pos, Color3.fromRGB(255, 80, 80), 10)
	end,
	poof = function(pos)
		Feedback.ring(pos, Color3.fromRGB(240, 240, 240), 6)
	end,
	struggle = function(pos)
		Feedback.float(pos + Vector3.new(0, 3, 0), "끼익!", Color3.fromRGB(255, 200, 80))
	end,
	banana = function(pos)
		Feedback.float(pos + Vector3.new(0, 3, 0), "🍌 냠냠", Color3.fromRGB(255, 240, 100))
	end,
	net = function(pos)
		Feedback.ring(pos, Color3.fromRGB(150, 240, 110), 14)
		Feedback.float(pos + Vector3.new(0, 3, 0), "🌿 그물 구조!", Color3.fromRGB(170, 255, 140), 1.2)
	end,
	dive = function(pos)
		Feedback.ring(pos, Color3.fromRGB(255, 120, 60), 12, 0.4)
	end,
	wake = function(pos, name)
		Feedback.float(pos, "❗ " .. tostring(name or ""), Color3.fromRGB(255, 120, 100), 1.2)
	end,
}

function Feedback.play(kind: string, pos: Vector3, extra: any)
	local fn = KINDS[kind]
	if fn and typeof(pos) == "Vector3" then
		fn(pos, extra)
	end
end

return Feedback
