-- 꾸미기 2차: 층별 테마 장식 · 광장 가로등 · 기지 장식 · 해변 야자수 · 장식 덩굴 · 줄기 버섯
-- 모든 장식은 CanCollide/CanQuery를 꺼서 등반·착지 판정에 영향을 주지 않는다.
local Shared = game:GetService("ReplicatedStorage").WTShared
local Config = require(Shared.WTConfig)
local Geometry = require(Shared.Geometry)
local Build = require(script.Parent.Util.Build)

local Decor = {}

local R = Config.TrunkRadius
local T = Config.DeckThickness
local LEAF_DARK = Color3.fromRGB(60, 140, 55)
local LEAF_MID = Color3.fromRGB(95, 180, 70)
local WARM = Color3.fromRGB(255, 205, 130)

local function d(parent, name, size, cf, color, material, shape)
	return Build.part({
		Name = name,
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		Shape = shape,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

local function ball(parent, name, dia, pos, color, material)
	return d(parent, name, Vector3.one * dia, CFrame.new(pos), color, material, Enum.PartType.Ball)
end

-- 세로 원통 (Roblox 원통 축은 X라서 Z로 90도 돌린다)
local function column(parent, name, h, w, basePos, color, material)
	return d(parent, name, Vector3.new(h, w, w), CFrame.new(basePos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), color, material, Enum.PartType.Cylinder)
end

local function mushroom(parent, pos, s, capColor)
	column(parent, "MushStem", 1.6 * s, 0.9 * s, pos, Color3.fromRGB(245, 235, 215))
	ball(parent, "MushCap", 2.6 * s, pos + Vector3.new(0, 1.9 * s, 0), capColor)
	for k = 1, 3 do
		local o = Geometry.polar(k * 120, 0.8 * s, 2.6 * s)
		ball(parent, "MushDot", 0.5 * s, pos + o, Color3.fromRGB(255, 255, 250))
	end
end

local function flowerPatch(parent, rng, center, spread, colors, n)
	for _ = 1, n do
		local p = center + Vector3.new(rng:NextNumber(-spread, spread), 0, rng:NextNumber(-spread, spread))
		column(parent, "Stem", 1.2, 0.25, p, LEAF_MID)
		ball(parent, "Flower", rng:NextNumber(1.1, 1.6), p + Vector3.new(0, 1.3, 0), colors[rng:NextInteger(1, #colors)])
	end
end

local function nearVine(pos)
	for _, v in Geometry.Vines do
		local a = Vector3.new(v.bottom.X, 0, v.bottom.Z)
		if (Vector3.new(pos.X, 0, pos.Z) - a).Magnitude < 14 then
			return true
		end
	end
	return false
end

-- 바나나 송이 (가지 밑에 매달림)
local function bananas(parent, top)
	column(parent, "BananaStem", 2.5, 0.5, top - Vector3.new(0, 2.5, 0), Color3.fromRGB(110, 90, 50))
	for k = 1, 6 do
		local a = k * 60
		local o = Geometry.polar(a, 0.9, -1.4 - (k % 2) * 0.8)
		d(parent, "Banana", Vector3.new(2.6, 0.6, 0.6), CFrame.new(top + o) * CFrame.Angles(0, math.rad(-a), math.rad(70)), Color3.fromRGB(255, 220, 60))
	end
end

-- 넓은 열대 잎 (가지 옆으로 늘어짐)
local function bigLeaf(parent, pos, outward, len, color)
	local cf = CFrame.lookAt(pos, pos + outward) * CFrame.Angles(math.rad(-25), 0, 0) * CFrame.new(0, 0, -len / 2)
	d(parent, "BigLeaf", Vector3.new(len * 0.45, 0.3, len), cf, color, Enum.Material.Grass)
	d(parent, "LeafRib", Vector3.new(0.25, 0.35, len * 0.95), cf, Color3.fromRGB(150, 200, 90))
end

-- 층별 테마
local THEME = {
	[1] = { flowers = { Color3.fromRGB(255, 140, 180), Color3.fromRGB(255, 250, 240), Color3.fromRGB(190, 150, 255) }, mush = Color3.fromRGB(235, 70, 60) },
	[2] = { flowers = { Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 140, 50), Color3.fromRGB(255, 240, 180) }, mush = Color3.fromRGB(250, 160, 40) },
}

local function decorateFloor(root, f)
	local folder = Instance.new("Folder")
	folder.Name = "Decor_F" .. f.Id
	folder.Parent = root
	local rng = Random.new(100 + f.Id)
	local th = THEME[f.Id] or THEME[1]
	for _, a in f.BranchAngles do
		local side = Geometry.polar(a + 90, 1, 0)
		local out = Geometry.polar(a, 1, 0)
		local inset = f.BranchWidth / 2 - 4
		for r = f.RingOuter + 14, f.BranchOuter - 20, 22 do
			for _, sgn in { -1, 1 } do
				local p = Geometry.polar(a, r + rng:NextNumber(-4, 4), f.Y) + side * sgn * inset
				if rng:NextNumber() < 0.5 then
					flowerPatch(folder, rng, p, 2.5, th.flowers, 4)
				else
					mushroom(folder, p, rng:NextNumber(0.8, 1.3), th.mush)
				end
				-- 가지 옆면으로 늘어진 잎 (밖으로)
				bigLeaf(folder, p + side * sgn * 4 - Vector3.new(0, 1, 0), side * sgn + out * 0.2, rng:NextNumber(7, 11), if f.Id == 2 then LEAF_DARK else LEAF_MID)
			end
			if f.Id == 2 then
				bananas(folder, Geometry.polar(a, r, f.Y - T) + side * rng:NextNumber(-inset, inset))
			end
		end
		-- 가지 끝 랜턴 (미끄럼틀 입구 표시를 돕는 따뜻한 빛)
		local tip = Geometry.polar(a, f.BranchOuter - 6, f.Y)
		for _, sgn in { -1, 1 } do
			local base = tip + side * sgn * (f.BranchWidth / 2 - 2)
			column(folder, "LanternPost", 6, 0.6, base, Color3.fromRGB(90, 60, 40), Enum.Material.Wood)
			local lamp = ball(folder, "Lantern", 1.6, base + Vector3.new(0, 6.6, 0), WARM, Enum.Material.Neon)
			local light = Instance.new("PointLight")
			light.Color = WARM
			light.Range = 16
			light.Brightness = 1.2
			light.Shadows = false
			light.Parent = lamp
		end
	end
	-- 원형 발판 바깥 가장자리: 꽃·버섯 (가지 입구와 덩굴 근처는 비움)
	for k = 1, 28 do
		local a = k * (360 / 28) + rng:NextNumber(-3, 3)
		local nearBranch = false
		for _, b in f.BranchAngles do
			local diff = math.abs(((a - b + 180) % 360) - 180)
			if diff < 12 then
				nearBranch = true
			end
		end
		local p = Geometry.polar(a, f.RingOuter - 5, f.Y)
		if not nearBranch and not nearVine(p) then
			if k % 3 == 0 then
				mushroom(folder, p, rng:NextNumber(0.9, 1.4), th.mush)
			else
				flowerPatch(folder, rng, p, 2, th.flowers, 3)
			end
		end
	end
	-- 원형 발판 밑으로 늘어진 장식 덩굴 (잡는 덩굴보다 가늘고 짙다)
	for k = 1, 14 do
		local a = k * (360 / 14) + 9
		local p = Geometry.polar(a, f.RingOuter - 1, f.Y - T)
		if not nearVine(p) then
			local len = rng:NextNumber(10, 26)
			d(folder, "HangVine", Vector3.new(0.5, len, 0.5), CFrame.new(p - Vector3.new(0, len / 2, 0)), Color3.fromRGB(55, 120, 50), Enum.Material.Grass)
			for j = 1, math.floor(len / 6) do
				ball(folder, "HangLeaf", rng:NextNumber(1.4, 2.2), p - Vector3.new(0, j * 6, 0) + Geometry.polar(rng:NextNumber(0, 360), 0.6, 0), LEAF_MID, Enum.Material.Grass)
			end
		end
	end
end

local function decorateSprouts(root)
	local folder = Instance.new("Folder")
	folder.Name = "Decor_Sprout"
	folder.Parent = root
	local S = Config.Sprout
	local rng = Random.new(77)
	for _, a in S.Angles do
		for k = 1, 5 do
			local ang = a - S.Span / 2 + 4 + rng:NextNumber(0, S.Span - 8)
			local p = Geometry.polar(ang, rng:NextNumber(R + 12, S.Outer - 6), S.Y)
			-- 새싹: 두 장짜리 떡잎
			column(folder, "SproutStem", 1.8, 0.3, p, Color3.fromRGB(140, 210, 90))
			for _, sgn in { -1, 1 } do
				d(folder, "SproutLeaf", Vector3.new(1.8, 0.2, 1.0), CFrame.new(p + Vector3.new(sgn * 0.8, 1.9, 0)) * CFrame.Angles(0, 0, math.rad(sgn * 20)), Color3.fromRGB(170, 235, 110), Enum.Material.Grass)
			end
			-- 이슬방울
			local dew = ball(folder, "Dew", 0.7, p + Vector3.new(0.9, 2.3, 0), Color3.fromRGB(200, 240, 255), Enum.Material.Glass)
			dew.Transparency = 0.3
		end
	end
end

local function decorateTrunk(root)
	local folder = Instance.new("Folder")
	folder.Name = "Decor_Trunk"
	folder.Parent = root
	local rng = Random.new(9)
	-- 선반 버섯: 줄기에 붙은 반원 판
	for i = 1, 22 do
		local a = rng:NextNumber(0, 360)
		local y = rng:NextNumber(14, Config.TrunkHeight - 20)
		local w = rng:NextNumber(5, 9)
		local p = Geometry.polar(a, R + w * 0.3, y)
		local col = if i % 3 == 0 then Color3.fromRGB(240, 170, 80) else Color3.fromRGB(235, 215, 180)
		d(folder, "ShelfFungus", Vector3.new(1, w, w), CFrame.lookAt(p, p + Geometry.polar(a, 1, 0)) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	end
	-- 줄기를 감는 장식 담쟁이 (나선)
	for k = 0, 2 do
		local a0 = k * 120
		for y = 6, Config.TrunkHeight - 10, 5 do
			local a = a0 + y * 0.9
			local p = Geometry.polar(a, R + 0.8, y)
			d(folder, "Ivy", Vector3.new(4, 1, 0.6), CFrame.lookAt(p, p + Geometry.polar(a, 1, 0)) * CFrame.Angles(0, 0, math.rad(-35)), LEAF_DARK, Enum.Material.Grass)
			if y % 15 == 1 then
				ball(folder, "IvyLeaf", 2, p + Geometry.polar(a, 0.6, 0), LEAF_MID, Enum.Material.Grass)
			end
		end
	end
end

local function decoratePlaza(root)
	local folder = Instance.new("Folder")
	folder.Name = "Decor_Plaza"
	folder.Parent = root
	local rng = Random.new(55)
	-- 광장 테두리 돌
	for k = 1, 60 do
		local a = k * 6
		local p = Geometry.polar(a, Config.PlazaOuter + rng:NextNumber(-1, 1), 0.6)
		local g = rng:NextInteger(170, 200)
		d(folder, "EdgeStone", Vector3.new(rng:NextNumber(5, 8), rng:NextNumber(1.2, 2), 3), CFrame.lookAt(p, Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(g, g - 10, g - 25), Enum.Material.Cobblestone)
	end
	-- 가로등 (뿌리 둔덕 사이, 광장 안쪽)
	for k = 1, Config.BaseSockets do
		local a = Geometry.baseAngle(k) + 8
		local base = Geometry.polar(a, Config.PlazaOuter - 8, 0)
		column(folder, "LampPost", 11, 0.8, base, Color3.fromRGB(70, 50, 35), Enum.Material.Wood)
		d(folder, "LampArm", Vector3.new(0.5, 0.5, 3), CFrame.lookAt(base + Vector3.new(0, 11, 0), Vector3.new(0, 11, 0)) * CFrame.new(0, 0, -1.2), Color3.fromRGB(70, 50, 35), Enum.Material.Wood)
		local lp = base + Vector3.new(0, 10, 0) + (Vector3.new(0, 0, 0) - base).Unit * 2.4
		local lamp = ball(folder, "Lamp", 2, lp, WARM, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = WARM
		light.Range = 22
		light.Brightness = 1.4
		light.Shadows = false
		light.Parent = lamp
		-- 가로등 밑 꽃밭
		flowerPatch(folder, rng, base + Vector3.new(0, 0.2, 0), 3, { Color3.fromRGB(255, 120, 160), Color3.fromRGB(255, 215, 70), Color3.fromRGB(255, 255, 245) }, 5)
	end
end

local function decorateBases(root)
	local folder = Instance.new("Folder")
	folder.Name = "Decor_Bases"
	folder.Parent = root
	local rng = Random.new(66)
	local S = Config.BaseSize
	for i = 1, Config.BaseSockets do
		local c = Geometry.baseCenter(i)
		local look = CFrame.lookAt(c, Vector3.zero)
		local color = Config.BaseColors[i]
		-- 깃발 (뒤쪽 모서리, 기지 색)
		local poleBase = (look * CFrame.new(S / 2 - 3, 0, S / 2 - 3)).Position
		column(folder, "FlagPole", 16, 0.6, poleBase, Color3.fromRGB(230, 230, 225))
		d(folder, "Flag", Vector3.new(0.2, 4, 7), look * CFrame.new(S / 2 - 3, 13.8, S / 2 - 6.5), color)
		ball(folder, "FlagTop", 1, poleBase + Vector3.new(0, 16.3, 0), Color3.fromRGB(255, 215, 70), Enum.Material.Neon)
		-- 입구 양쪽 화분
		for _, sgn in { -1, 1 } do
			local pot = (look * CFrame.new(sgn * (S / 2 - 4), 0.8, -S / 2 + 3)).Position
			column(folder, "Pot", 2.4, 3, pot, Color3.fromRGB(190, 105, 70))
			ball(folder, "PotBush", 3.4, pot + Vector3.new(0, 3.4, 0), LEAF_MID, Enum.Material.Grass)
			ball(folder, "PotFlower", 1.2, pot + Vector3.new(0.8, 4.8, 0.3), color)
			ball(folder, "PotFlower", 1.2, pot + Vector3.new(-0.7, 4.6, -0.6), Color3.fromRGB(255, 250, 240))
		end
		-- 바닥 디딤돌 길 (입구 → 천막)
		for k = 1, 4 do
			local sp = look * CFrame.new(rng:NextNumber(-1.5, 1.5) - k * 3, 0.85, -S / 2 + 6 + k * 6)
			d(folder, "SteppingStone", Vector3.new(1, 3.4, 3.4), sp * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(200, 190, 170), Enum.Material.Slate, Enum.PartType.Cylinder)
		end
	end
end

local function decorateBeach(root)
	local folder = Instance.new("Folder")
	folder.Name = "Decor_Beach"
	folder.Parent = root
	local rng = Random.new(88)
	for i = 1, 10 do
		local a = i * 36 + rng:NextNumber(-10, 10)
		local base = Geometry.polar(a, Config.IslandRadius - 18, 0)
		local out = Geometry.polar(a, 1, 0)
		-- 바다 쪽으로 휘는 야자 줄기
		local p = base
		local segs = 6
		for s = 1, segs do
			local lean = out * (s * 0.55) + Vector3.new(0, 4, 0)
			local q = p + lean
			d(folder, "PalmTrunk", Vector3.new(1.6 - s * 0.08, 1.6 - s * 0.08, lean.Magnitude + 0.3), CFrame.lookAt((p + q) / 2, q), if s % 2 == 0 then Color3.fromRGB(150, 110, 70) else Color3.fromRGB(130, 95, 60), Enum.Material.Wood)
			p = q
		end
		for k = 1, 7 do
			local dir = Geometry.polar(k * (360 / 7) + rng:NextNumber(-8, 8), 1, 0)
			local cf = CFrame.lookAt(p, p + dir) * CFrame.Angles(math.rad(-20), 0, 0) * CFrame.new(0, 0, -4)
			d(folder, "PalmLeaf", Vector3.new(2.6, 0.3, 9), cf, if k % 2 == 0 then LEAF_DARK else LEAF_MID, Enum.Material.Grass)
		end
		for k = 1, 3 do
			ball(folder, "Coconut", 1.1, p + Geometry.polar(k * 120, 0.8, -0.9), Color3.fromRGB(110, 75, 45))
		end
	end
	-- 조개·불가사리 포인트
	for i = 1, 24 do
		local a = rng:NextNumber(0, 360)
		local pos = Geometry.polar(a, rng:NextNumber(Config.IslandRadius - 26, Config.IslandRadius - 4), 0.15)
		local col = ({ Color3.fromRGB(255, 160, 140), Color3.fromRGB(255, 230, 200), Color3.fromRGB(255, 130, 90) })[rng:NextInteger(1, 3)]
		d(folder, "Shell", Vector3.new(0.3, 1.4, 1.4), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	end
end

function Decor.build(root)
	for _, f in Config.Floors do
		decorateFloor(root, f)
	end
	decorateSprouts(root)
	decorateTrunk(root)
	decoratePlaza(root)
	decorateBases(root)
	decorateBeach(root)
end

return Decor
