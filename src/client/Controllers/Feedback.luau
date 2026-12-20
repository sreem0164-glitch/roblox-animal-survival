-- 시각 피드백: 떠오르는 글자, 수익 숫자, 파티클·빛기둥, 카메라 FOV, 러닝머신 벨트 불빛
-- 모든 연출은 클라이언트 로컬 파트로 만들고 잠시 뒤 지운다(서버 부하 없음).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)

local player = Players.LocalPlayer
local Feedback = {}

local HUD = nil
local fxFolder = Instance.new("Folder")
fxFolder.Name = "ClientFx"
fxFolder.Parent = Workspace

local function anchorPart(pos: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(pos)
	p.Parent = fxFolder
	return p
end

-- 떠오르며 사라지는 글자
function Feedback.float(pos: Vector3, str: string, color: Color3?, size: number?)
	local s = size or 1
	local p = anchorPart(pos)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220 * s, 50 * s)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 140
	gui.StudsOffset = Vector3.new(0, 0, 0)
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.RichText = true
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	t.Text = str
	t.Parent = gui
	local life = 1.2
	TweenService:Create(gui, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 3.5, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(life * 0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, life * 0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(p, life + 0.1)
end

local function burst(pos: Vector3, color: Color3, count: number, speed: number, size: number?, life: number?)
	local p = anchorPart(pos)
	local att = Instance.new("Attachment")
	att.Parent = p
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size or 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new((life or 0.8) * 0.6, life or 0.8)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -12, 0)
	e.Rate = 0
	e.Parent = att
	e:Emit(count)
	Debris:AddItem(p, (life or 0.8) + 0.3)
end

local function ring(pos: Vector3, color: Color3, maxSize: number, time: number)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.2
	p.Size = Vector3.new(0.2, 1, 1)
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = fxFolder
	TweenService:Create(p, TweenInfo.new(time), { Size = Vector3.new(0.2, maxSize, maxSize), Transparency = 1 }):Play()
	Debris:AddItem(p, time + 0.1)
end

local function pillar(pos: Vector3, color: Color3, height: number, time: number)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.4
	p.Size = Vector3.new(3, height, 3)
	p.CFrame = CFrame.new(pos + Vector3.new(0, height / 2, 0))
	p.Parent = fxFolder
	TweenService:Create(p, TweenInfo.new(time), { Size = Vector3.new(0.3, height, 0.3), Transparency = 1 }):Play()
	Debris:AddItem(p, time + 0.1)
end

local function fovPunch(amount: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local base = 70
	cam.FieldOfView = base + amount
	TweenService:Create(cam, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { FieldOfView = base }):Play()
end

local function myRoot(): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function near(pos: Vector3, dist: number): boolean
	local r = myRoot()
	return r ~= nil and (r.Position - pos).Magnitude <= dist
end

function Feedback.fx(kind: string, pos: Vector3, extra: any)
	if kind == "pickup" then
		burst(pos, Color3.fromRGB(255, 240, 150), 18, 10)
		Feedback.float(pos + Vector3.new(0, 2, 0), "슝!", Color3.fromRGB(255, 240, 150), 0.8)
		if near(pos, 12) then
			fovPunch(6)
		end
	elseif kind == "wake" then
		-- 수호자 머리 위 큰 느낌표 + 충격파
		Feedback.float(pos, "❗", Color3.fromRGB(255, 70, 70), 2.2)
		ring(pos - Vector3.new(0, 3, 0), Color3.fromRGB(255, 80, 60), 30, 0.6)
		if extra then
			Feedback.float(pos + Vector3.new(0, 3, 0), tostring(extra) .. " 깨어남!", Color3.fromRGB(255, 120, 90), 1.2)
		end
	elseif kind == "catch" then
		burst(pos, Color3.fromRGB(255, 60, 60), 30, 14)
		ring(pos, Color3.fromRGB(255, 60, 60), 14, 0.4)
	elseif kind == "struggle" then
		Feedback.float(pos + Vector3.new(math.random() * 2 - 1, 1, 0), if math.random() < 0.5 then "끼익!" else "?!", Color3.fromRGB(255, 160, 120), 0.7)
		burst(pos, Color3.fromRGB(255, 150, 100), 5, 6, 0.3, 0.4)
	elseif kind == "banana" then
		burst(pos, Color3.fromRGB(255, 225, 60), 14, 7, 0.5)
	elseif kind == "success" then
		local color = if typeof(extra) == "Color3" then extra else Color3.fromRGB(255, 215, 70)
		burst(pos, color, 40, 18, 0.8, 1.2)
		burst(pos, Color3.fromRGB(255, 255, 255), 20, 12, 0.4, 1)
		pillar(pos - Vector3.new(0, 3, 0), color, 30, 1)
		ring(pos - Vector3.new(0, 3, 0), color, 20, 0.6)
	elseif kind == "fail" then
		burst(pos, Color3.fromRGB(120, 120, 120), 20, 8, 0.8, 0.9)
	elseif kind == "poof" then
		burst(pos + Vector3.new(0, 1, 0), Color3.fromRGB(230, 230, 230), 24, 6, 1, 0.8)
	elseif kind == "recallStart" then
		ring(pos - Vector3.new(0, 2.5, 0), Color3.fromRGB(110, 170, 255), 8, tonumber(extra) or 2)
	elseif kind == "recall" then
		pillar(pos - Vector3.new(0, 3, 0), Color3.fromRGB(110, 170, 255), 20, 0.7)
		burst(pos, Color3.fromRGB(150, 200, 255), 20, 10)
	elseif kind == "collect" then
		burst(pos + Vector3.new(0, 1, 0), Color3.fromRGB(255, 215, 70), 30, 12, 0.6)
		ring(pos, Color3.fromRGB(255, 215, 70), 12, 0.5)
	elseif kind == "facility" or kind == "upgrade" then
		burst(pos + Vector3.new(0, 2, 0), Color3.fromRGB(120, 255, 140), 30, 12)
		pillar(pos, Color3.fromRGB(120, 255, 140), 16, 0.8)
	elseif kind == "rareSpawn" then
		local color = if typeof(extra) == "Color3" then extra else Color3.fromRGB(255, 200, 60)
		pillar(pos, color, 40, 2.5)
	elseif kind == "successScreen" then
		if HUD then
			HUD.big("🎉 운반 성공!", tostring(extra or ""):gsub("\n", " · "), Color3.fromRGB(255, 220, 80))
		end
		fovPunch(-8)
	elseif kind == "failScreen" then
		if HUD then
			HUD.big("❌ 운반 실패", tostring(extra or ""), Color3.fromRGB(255, 90, 90))
			HUD.flash(Color3.fromRGB(255, 0, 0))
		end
		fovPunch(10)
	end
end

-- 내 기지 원숭이 머리 위 "+수익" 숫자 (2초마다)
local function incomeTicks()
	local bases = Workspace:FindFirstChild("Bases")
	local mine = bases and bases:FindFirstChild("Base_" .. player.UserId)
	local monkeys = mine and mine:FindFirstChild("Monkeys")
	if not monkeys then
		return
	end
	local r = myRoot()
	if not r then
		return
	end
	for _, m in monkeys:GetChildren() do
		local income = m:GetAttribute("IncomePerSec")
		if m:IsA("Model") and income and income > 0 then
			local pivot = m:GetPivot().Position
			if (pivot - r.Position).Magnitude < 90 then
				Feedback.float(pivot + Vector3.new(0, 3, 0), "+" .. Format.num(income * 2), Color3.fromRGB(255, 220, 80), 0.6)
			end
		end
	end
end

-- 내 러닝머신 벨트 불빛: 훈련 중이면 줄무늬가 흐르듯 깜빡인다
local stripes: { BasePart } = {}
local function findStripes()
	table.clear(stripes)
	local bases = Workspace:FindFirstChild("Bases")
	local mine = bases and bases:FindFirstChild("Base_" .. player.UserId)
	if not mine then
		return
	end
	for _, d in mine:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "TreadmillStripe" then
			table.insert(stripes, d)
		end
	end
	table.sort(stripes, function(a, b)
		return a.Position.Magnitude < b.Position.Magnitude
	end)
end

function Feedback.init(hud)
	HUD = hud
	local acc, stripeT = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 2 then
			acc = 0
			incomeTicks()
			if #stripes == 0 then
				findStripes()
			end
		end
		if #stripes > 0 then
			local training = player:GetAttribute("Training") == true
			stripeT += dt * (if training then 8 else 0)
			for i, s in stripes do
				if training then
					local k = (math.sin(stripeT - i * 1.1) + 1) / 2
					s.Color = Color3.fromRGB(60, 60, 70):Lerp(Color3.fromRGB(120, 255, 140), k)
				else
					s.Color = Color3.fromRGB(60, 60, 70)
				end
			end
		end
	end)
end

return Feedback
