-- 세계수 회색 시험 맵 생성 (기본 Part만 사용)
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage").WTShared
local Config = require(Shared.WTConfig)
local Geometry = require(Shared.Geometry)
local Build = require(script.Parent.Util.Build)

local WorldBuilder = {}

local BARK = Color3.fromRGB(125, 85, 55)
local BARK_DARK = Color3.fromRGB(100, 68, 45)
local GRIP = Color3.fromRGB(250, 205, 40)
local LEAF = Color3.fromRGB(110, 200, 70)

local function part(props)
	return Build.part(props)
end

-- 바닥에 놓는 부채꼴/띠 조각: 각도 a에서 r0~r1, 폭 w, 높이 h, 윗면 y
local function radialBlock(parent, name, a, r0, r1, w, h, topY, color, material, collide)
	local mid = (r0 + r1) / 2
	local c = Geometry.polar(a, mid, topY - h / 2)
	local dir = Geometry.polar(a, 1, 0)
	return part({
		Name = name,
		Size = Vector3.new(w, h, r1 - r0),
		CFrame = CFrame.lookAt(c, c + dir),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		CanCollide = if collide == nil then true else collide,
		Parent = parent,
	})
end

-- 원형 띠 (조각을 둘러 붙여 근사). 윗면 y
local function ring(parent, name, r0, r1, topY, thick, color, material, segments)
	local n = segments or 32
	local mid = (r0 + r1) / 2
	local chord = 2 * mid * math.tan(math.pi / n) + 1
	for i = 1, n do
		local a = (i - 0.5) * 360 / n
		local c = Geometry.polar(a, mid, topY - thick / 2)
		part({
			Name = name,
			Size = Vector3.new(chord * (r1 / mid), thick, r1 - r0),
			CFrame = CFrame.lookAt(c, c + Geometry.polar(a, 1, 0)),
			Color = color,
			Material = material or Enum.Material.Grass,
			Parent = parent,
		})
	end
end

local function buildIsland(root)
	part({ Name = "Ocean", Size = Vector3.new(Config.OceanSize, 1, Config.OceanSize), CFrame = CFrame.new(0, -3, 0), Color = Color3.fromRGB(40, 150, 220), Material = Enum.Material.SmoothPlastic, Transparency = 0.15, CanCollide = false, Parent = root })
	-- 바다 밑 안전 바닥: 빠지면 해변으로 돌려보낸다 (서버 Main에서 처리)
	part({ Name = "SeaFloor", Size = Vector3.new(Config.OceanSize, 2, Config.OceanSize), CFrame = CFrame.new(0, -12, 0), Color = Color3.fromRGB(30, 90, 140), Transparency = 1, Parent = root })
	Build.disk("Sand", Vector3.zero, Config.IslandRadius, 0, Color3.fromRGB(235, 215, 160), Enum.Material.Sand, root)
	Build.disk("Grass", Vector3.zero, Config.IslandRadius - 30, 0.1, Color3.fromRGB(110, 175, 80), Enum.Material.Grass, root)
	Build.disk("Plaza", Vector3.zero, Config.PlazaOuter, 0.2, Color3.fromRGB(205, 180, 140), Enum.Material.Cobblestone, root)
	-- 해변 바위 몇 개
	for i = 1, 16 do
		local a = i * 22.5 + 7
		local p = Geometry.polar(a, Config.IslandRadius - 6, 2)
		part({ Name = "Rock", Size = Vector3.new(14, 7, 12), CFrame = CFrame.new(p) * CFrame.Angles(0, math.rad(a * 3), 0), Color = Color3.fromRGB(130, 130, 135), Material = Enum.Material.Slate, Parent = root })
	end
end

local function buildTrunk(root)
	local n = Config.TrunkSegments
	local R = Config.TrunkRadius
	local H = Config.TrunkHeight
	local width = 2 * R * math.tan(math.pi / n) + 0.6
	local trunk = Instance.new("Folder")
	trunk.Name = "Trunk"
	trunk.Parent = root
	for i = 1, n do
		local a = (i - 0.5) * 360 / n
		-- 각진 껍질: 판마다 두께를 조금씩 다르게
		local depth = 6 + (i % 3) * 2
		local c = Geometry.polar(a, R - depth / 2, H / 2)
		local p = part({
			Name = "Bark",
			Size = Vector3.new(width, H, depth),
			CFrame = CFrame.lookAt(c, Geometry.polar(a, R * 2, H / 2)),
			Color = if i % 2 == 0 then BARK else BARK_DARK,
			Material = Enum.Material.Wood,
			Parent = trunk,
		})
		p:SetAttribute("Trunk", true)
		-- 세로 골 (표면에서 살짝 튀어나온 능선)
		if i % 2 == 0 then
			local rc = Geometry.polar(a + 180 / n, R + 0.6, H / 2)
			part({ Name = "Ridge", Size = Vector3.new(2, H, 1.6), CFrame = CFrame.lookAt(rc, rc + Geometry.polar(a + 180 / n, 1, 0)), Color = BARK_DARK, Material = Enum.Material.Wood, CanCollide = false, Parent = trunk })
		end
	end
	-- 속을 채우는 기둥 (보이지 않음, 안으로 들어가지 못하게)
	part({ Name = "Core", Shape = Enum.PartType.Cylinder, Size = Vector3.new(H, R * 2 - 8, R * 2 - 8), CFrame = CFrame.new(0, H / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 1, Parent = trunk })
	-- 꼭대기 잎 덮개
	for i = 1, 10 do
		local a = i * 36
		local p = Geometry.polar(a, 60 + (i % 3) * 20, H + 10 + (i % 2) * 12)
		part({ Name = "Canopy", Size = Vector3.new(60, 22, 60), CFrame = CFrame.new(p), Color = LEAF, Material = Enum.Material.Grass, Parent = root })
	end
	-- 노란 손잡이 띠 (장식: 실제 등반은 기둥 어디서나 가능)
	local grips = Instance.new("Folder")
	grips.Name = "Grips"
	grips.Parent = root
	for col = 0, 11 do
		local a0 = col * 30 + 15
		for y = 6, H - 10, 7 do
			local a = a0 + math.sin(y / 25) * 6
			local p = Geometry.polar(a, R + 0.8, y)
			part({ Name = "Grip", Size = Vector3.new(2.2, 1.2, 1.2), CFrame = CFrame.lookAt(p, p + Geometry.polar(a, 1, 0)), Color = GRIP, Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, Parent = grips })
		end
	end
end

local function buildRoots(root)
	local folder = Instance.new("Folder")
	folder.Name = "Roots"
	folder.Parent = root
	for k = 1, Config.BaseSockets do
		local a = Geometry.rootAngle(k)
		-- 기둥 밑동의 굵은 뿌리 시작부 (기둥에 붙은 버팀 뿌리)
		local c = Geometry.polar(a, Config.TrunkRadius + 10, 9)
		part({ Name = "RootFlare", Size = Vector3.new(16, 18, 26), CFrame = CFrame.lookAt(c, c + Geometry.polar(a, 1, 0)) * CFrame.Angles(math.rad(-25), 0, 0), Color = BARK, Material = Enum.Material.Wood, Parent = folder })
		-- 광장 안: 낮은 둔덕 (걸어서 넘는다)
		radialBlock(folder, "LowRoot", a, Config.TrunkRadius + 18, Config.WalkwayOuter, Config.LowRootWidth, Config.LowRootHeight, Config.LowRootHeight, BARK, Enum.Material.Wood)
		-- 기지 사이: 넘을 수 없는 뿌리 벽
		radialBlock(folder, "WallRoot", a, Config.WalkwayOuter, Config.WallRootOuter, Config.WallRootWidth, Config.WallRootHeight, Config.WallRootHeight, BARK_DARK, Enum.Material.Wood)
	end
end

local function buildBases(root)
	local folder = Instance.new("Folder")
	folder.Name = "Bases"
	folder.Parent = root
	local bases = {}
	for i = 1, Config.BaseSockets do
		local a = Geometry.baseAngle(i)
		local c = Geometry.baseCenter(i)
		local look = CFrame.lookAt(c, Vector3.zero) -- 입구(-Z 로컬)가 세계수를 향함
		local S = Config.BaseSize
		local color = Config.BaseColors[i]
		local floor = part({ Name = "BaseFloor" .. i, Size = Vector3.new(S, 1, S), CFrame = look * CFrame.new(0, 0.3, 0), Color = Color3.fromRGB(130, 190, 90), Material = Enum.Material.Grass, Parent = folder })
		-- 울타리 (세계수 쪽은 입구로 열어 둠)
		for _, side in { { 0, S / 2, S, 0 }, { -S / 2, 0, S, 90 }, { S / 2, 0, S, 90 } } do
			part({ Name = "Fence", Size = Vector3.new(side[3], 3, 0.6), CFrame = look * CFrame.new(side[1], 1.8, side[2]) * CFrame.Angles(0, math.rad(side[4]), 0), Color = Color3.fromRGB(150, 110, 70), Material = Enum.Material.WoodPlanks, Parent = folder })
		end
		-- 색 천막 (콘셉트 이미지 1)
		local tent = look * CFrame.new(-S / 4, 0, S / 4)
		for _, o in { { -6, -6 }, { 6, -6 }, { -6, 6 }, { 6, 6 } } do
			part({ Name = "TentPole", Size = Vector3.new(0.6, 8, 0.6), CFrame = tent * CFrame.new(o[1], 4, o[2]), Color = Color3.fromRGB(120, 85, 55), Parent = folder })
		end
		part({ Name = "TentRoof", Size = Vector3.new(15, 1, 15), CFrame = tent * CFrame.new(0, 8.5, 0), Color = color, Parent = folder })
		local signPos = look * CFrame.new(0, 0, -S / 2 - 3)
		local board = Build.sign(signPos * CFrame.Angles(0, math.rad(180), 0), "기지 " .. i, folder, 8)
		bases[i] = { index = i, center = c, cf = look, floor = floor, sign = board, angle = a }
	end
	return bases
end

local function buildFloor(root, f)
	local folder = Instance.new("Folder")
	folder.Name = "Floor" .. f.Id
	folder.Parent = root
	local T = Config.DeckThickness
	ring(folder, "Ledge", Config.TrunkRadius - 2, f.RingOuter, f.Y, T, f.Color, Enum.Material.Grass, 36)
	for _, a in f.BranchAngles do
		-- 가지 (아래 나무 + 위 잎 발판)
		radialBlock(folder, "Branch", a, f.RingOuter - 4, f.BranchOuter, f.BranchWidth, T, f.Y, f.Color, Enum.Material.Grass)
		radialBlock(folder, "BranchWood", a, Config.TrunkRadius, f.BranchOuter - 10, f.BranchWidth * 0.5, 8, f.Y - T, BARK, Enum.Material.Wood)
		-- 가지 끝 잎 덩어리
		local tip = Geometry.polar(a, f.BranchOuter - 6, f.Y + 5)
		part({ Name = "LeafBush", Size = Vector3.new(14, 8, 14), CFrame = CFrame.new(tip + Geometry.polar(a + 90, f.BranchWidth / 2 - 4, 0)), Color = LEAF, Material = Enum.Material.Grass, CanCollide = false, Parent = folder })
		-- 가장자리 낮은 울타리 (가지 양옆)
		for _, side in { -1, 1 } do
			local mid = (f.RingOuter + f.BranchOuter) / 2
			local p = Geometry.polar(a, mid, f.Y + 1) + Geometry.polar(a + 90, side * (f.BranchWidth / 2 - 0.5), 0)
			part({ Name = "Rail", Size = Vector3.new(0.6, 2, f.BranchOuter - f.RingOuter), CFrame = CFrame.lookAt(p, p + Geometry.polar(a, 1, 0)), Color = Color3.fromRGB(150, 110, 70), Material = Enum.Material.WoodPlanks, Parent = folder })
		end
	end
	-- 층 표지판 (기둥 둘레 4곳)
	for i = 0, 3 do
		local a = i * 90 + 20
		local p = Geometry.polar(a, Config.TrunkRadius + 3, f.Y)
		Build.sign(CFrame.lookAt(p, p + Geometry.polar(a, 1, 0)), f.Name, folder, 12)
	end
end

local function buildVines(root)
	local folder = Instance.new("Folder")
	folder.Name = "Vines"
	folder.Parent = root
	for i, v in Geometry.Vines do
		local len = (v.top - v.bottom).Magnitude
		local mid = (v.top + v.bottom) / 2
		local p = part({ Name = "Vine" .. i, Size = Vector3.new(1.2, len, 1.2), CFrame = CFrame.new(mid), Color = Color3.fromRGB(70, 160, 60), Material = Enum.Material.Grass, CanCollide = false, Parent = folder })
		p:SetAttribute("VineIndex", i)
		-- 잎 마디
		for y = 0, len, 6 do
			part({ Name = "VineLeaf", Size = Vector3.new(2.4, 0.4, 1.4), CFrame = CFrame.new(v.bottom + Vector3.new(0, y, 0)) * CFrame.Angles(0, math.rad(y * 37), math.rad(20)), Color = LEAF, CanCollide = false, CanQuery = false, Parent = folder })
		end
	end
end

local function buildSlides(root)
	local folder = Instance.new("Folder")
	folder.Name = "Slides"
	folder.Parent = root
	local W = Config.Slide.Width
	for si, sl in Geometry.Slides do
		local pts = sl.points
		for i = 2, #pts do
			local a, b = pts[i - 1], pts[i]
			local mid = (a + b) / 2
			local len = (b - a).Magnitude + 0.4
			local cf = CFrame.lookAt(mid, b)
			-- 바닥 (탑승자는 경로를 따라 움직이므로 충돌 끔)
			part({ Name = "SlideBed", Size = Vector3.new(W, 0.6, len), CFrame = cf * CFrame.new(0, -0.3, 0), Color = Color3.fromRGB(150, 225, 70), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
			for _, side in { -1, 1 } do
				part({ Name = "SlideWall", Size = Vector3.new(0.6, 2.2, len), CFrame = cf * CFrame.new(side * W / 2, 0.8, 0) * CFrame.Angles(0, 0, math.rad(side * -20)), Color = Color3.fromRGB(120, 200, 60), CanCollide = false, Parent = folder })
			end
		end
		-- 입구 표시
		local start = pts[1]
		local mark = part({ Name = "SlideEntrance" .. si, Size = Vector3.new(W, 0.4, 6), CFrame = CFrame.lookAt(start, pts[2]) * CFrame.new(0, 0.2, 2), Color = Color3.fromRGB(255, 255, 120), Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
		local label = Build.label(mark, 5, 200, 40, 120)
		label.Text = "🛝 " .. sl.name
	end
end

local function buildNets(root)
	local folder = Instance.new("Folder")
	folder.Name = "Nets"
	folder.Parent = root
	for _, n in Geometry.Nets do
		local p = radialBlock(folder, "LeafNet", n.angle, n.r0, n.r1, n.width, 1.2, n.y, Color3.fromRGB(150, 230, 110), Enum.Material.Grass)
		p.Transparency = 0.25
		p:SetAttribute("LeafNet", true)
	end
end

-- 새싹 가지 (첫 5초 연습 단계): 기둥에 붙은 부채꼴 발판 + 짧은 미끄럼틀
local function buildSprouts(root)
	local folder = Instance.new("Folder")
	folder.Name = "Sprouts"
	folder.Parent = root
	local S = Config.Sprout
	local T = Config.DeckThickness
	local n = 6
	local step = S.Span / n
	local width = 2 * S.Outer * math.tan(math.rad(step / 2)) + 1
	for _, a in S.Angles do
		for k = 1, n do
			local ang = a - S.Span / 2 + (k - 0.5) * step
			radialBlock(folder, "SproutDeck", ang, Config.TrunkRadius - 2, S.Outer, width, T, S.Y, S.Color, Enum.Material.Grass)
		end
		radialBlock(folder, "SproutWood", a, Config.TrunkRadius, S.Outer - 8, 14, 6, S.Y - T, BARK, Enum.Material.Wood)
		local p = Geometry.polar(a + 12, Config.TrunkRadius + 4, S.Y)
		Build.sign(CFrame.lookAt(p, p + Geometry.polar(a + 12, 1, 0)), "🌱 " .. S.Name, folder, 10)
	end
end

-- 광장 시설 자리 (검토용 회색 상자): 상점, 훈련소
local function buildPlazaFacilities(root)
	local folder = Instance.new("Folder")
	folder.Name = "PlazaFacilities"
	folder.Parent = root
	for _, f in { { name = "상점 자리 (시험 범위 밖)", a = 0 }, { name = "훈련소 자리 (시험 범위 밖)", a = 180 } } do
		local c = Geometry.polar(f.a, 165, 5)
		local box = part({ Name = "Facility", Size = Vector3.new(20, 10, 16), CFrame = CFrame.lookAt(c, Vector3.new(0, 5, 0)), Color = Color3.fromRGB(180, 180, 185), Material = Enum.Material.Concrete, Parent = folder })
		local label = Build.label(box, 8, 220, 40, 150)
		label.Text = f.name
	end
end

function WorldBuilder.build()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = Workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local root = Instance.new("Folder")
	root.Name = "WorldTree"
	root.Parent = Workspace

	buildIsland(root)
	buildTrunk(root)
	buildRoots(root)
	local bases = buildBases(root)
	for _, f in Config.Floors do
		buildFloor(root, f)
	end
	buildVines(root)
	buildSlides(root)
	buildNets(root)
	buildSprouts(root)
	buildPlazaFacilities(root)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(0, 0.5, Config.PlazaOuter - 20)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Transparency = 0.5
	spawn.Parent = root

	Lighting.ClockTime = 13
	Lighting.Brightness = 2.2
	local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atm.Density = 0.25
	atm.Haze = 1
	atm.Color = Color3.fromRGB(200, 230, 255)
	atm.Parent = Lighting

	WorldBuilder.Root = root
	WorldBuilder.Bases = bases
	return root, bases
end

return WorldBuilder
