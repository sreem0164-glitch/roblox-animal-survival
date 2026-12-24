-- 높이에 따라 바뀌는 색감(층별 색 대본) + 세계수 둘레를 도는 새 (이 플레이어 화면에서만)
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Ambience = {}

-- 높이별 대기 색: 지상(바닷가 하늘) → 1층(싱그러운 초록) → 2층(바나나 금빛) → 꼭대기(시원한 하늘)
local KEYS = {
	{ y = 0, color = Color3.fromRGB(195, 225, 235), decay = Color3.fromRGB(120, 150, 130), tint = Color3.fromRGB(255, 250, 240), density = 0.3 },
	{ y = 95, color = Color3.fromRGB(190, 235, 200), decay = Color3.fromRGB(100, 160, 95), tint = Color3.fromRGB(245, 255, 240), density = 0.3 },
	{ y = 220, color = Color3.fromRGB(250, 232, 175), decay = Color3.fromRGB(185, 155, 90), tint = Color3.fromRGB(255, 246, 225), density = 0.28 },
	{ y = 320, color = Color3.fromRGB(205, 222, 255), decay = Color3.fromRGB(140, 160, 205), tint = Color3.fromRGB(245, 248, 255), density = 0.24 },
}

local function sample(y)
	if y <= KEYS[1].y then
		return KEYS[1], KEYS[1], 0
	end
	for i = 1, #KEYS - 1 do
		local a, b = KEYS[i], KEYS[i + 1]
		if y <= b.y then
			return a, b, (y - a.y) / (b.y - a.y)
		end
	end
	return KEYS[#KEYS], KEYS[#KEYS], 0
end

local function makeBird(folder, rng)
	local body = Instance.new("Part")
	body.Size = Vector3.new(1.2, 1, 2.6)
	body.Color = rng:NextNumber() < 0.5 and Color3.fromRGB(255, 255, 250) or Color3.fromRGB(80, 90, 110)
	local wings = {}
	for _, sgn in { -1, 1 } do
		local w = Instance.new("Part")
		w.Size = Vector3.new(3.4, 0.2, 1.6)
		w.Color = body.Color
		table.insert(wings, { part = w, sgn = sgn })
	end
	for _, p in { body, wings[1].part, wings[2].part } do
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = folder
	end
	return {
		body = body,
		wings = wings,
		r = rng:NextNumber(150, 280),
		y = rng:NextNumber(110, 270),
		w = rng:NextNumber(0.08, 0.16) * (rng:NextNumber() < 0.5 and -1 or 1),
		phase = rng:NextNumber(0, math.pi * 2),
		flap = rng:NextNumber(5, 8),
	}
end

function Ambience.init()
	local player = Players.LocalPlayer
	local folder = Instance.new("Folder")
	folder.Name = "WTBirds"
	folder.Parent = Workspace
	local rng = Random.new()
	local birds = {}
	for _ = 1, 6 do
		table.insert(birds, makeBird(folder, rng))
	end
	local cur = nil
	RunService.RenderStepped:Connect(function(dt)
		-- 새
		local t = os.clock()
		for _, b in birds do
			local a = b.phase + t * b.w
			local pos = Vector3.new(math.cos(a) * b.r, b.y + math.sin(t * 0.7 + b.phase) * 6, math.sin(a) * b.r)
			local tangent = Vector3.new(-math.sin(a), 0, math.cos(a)) * math.sign(b.w)
			local cf = CFrame.lookAt(pos, pos + tangent)
			b.body.CFrame = cf
			local flap = math.sin(t * b.flap + b.phase) * 0.6
			for _, w in b.wings do
				w.part.CFrame = cf * CFrame.new(w.sgn * 0.6, 0.2, 0) * CFrame.Angles(0, 0, w.sgn * flap) * CFrame.new(w.sgn * 1.7, 0, 0)
			end
		end
		-- 높이별 색감
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		local cc = Lighting:FindFirstChild("WTColor")
		if not hrp or not atm then
			return
		end
		local a, b, k = sample((hrp :: BasePart).Position.Y)
		local want = {
			color = a.color:Lerp(b.color, k),
			decay = a.decay:Lerp(b.decay, k),
			tint = a.tint:Lerp(b.tint, k),
			density = a.density + (b.density - a.density) * k,
		}
		local s = math.min(1, dt * 1.5)
		if not cur then
			cur = want
		else
			cur.color = cur.color:Lerp(want.color, s)
			cur.decay = cur.decay:Lerp(want.decay, s)
			cur.tint = cur.tint:Lerp(want.tint, s)
			cur.density += (want.density - cur.density) * s
		end
		atm.Color = cur.color
		atm.Decay = cur.decay
		atm.Density = cur.density
		if cc and cc:IsA("ColorCorrectionEffect") then
			cc.TintColor = cur.tint
		end
	end)
end

return Ambience
