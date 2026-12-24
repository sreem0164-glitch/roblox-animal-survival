-- 세계수 시험 맵 생성 (기본 Part만 사용) + 배경·조명 1차 아트 패스
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage").WTShared
local Config = require(Shared.WTConfig)
local Geometry = require(Shared.Geometry)
local Build = require(script.Parent.Util.Build)
local Decor = require(script.Parent.Decor)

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
	part({ Name = "Ocean", Size = Vector3.new(Config.OceanSize, 1, Config.OceanSize), CFrame = CFrame.new(0, -3, 0), Color = Color3.fromRGB(35, 150, 205), Material = Enum.Material.SmoothPlastic, Transparency = 0.1, CanCollide = false, Parent = root })
	-- 바다 밑 안전 바닥: 빠지면 해변으로 돌려보낸다 (서버 Main에서 처리)
	part({ Name = "SeaFloor", Size = Vector3.new(Config.OceanSize, 2, Config.OceanSize), CFrame = CFrame.new(0, -12, 0), Color = Color3.fromRGB(30, 90, 140), Transparency = 1, Parent = root })
	Build.disk("Sand", Vector3.zero, Config.IslandRadius, 0, Color3.fromRGB(235, 215, 160), Enum.Material.Sand, root)
	Build.disk("Grass", Vector3.zero, Config.IslandRadius - 30, 0.1, Color3.fromRGB(110, 175, 80), Enum.Material.Grass, root)
	Build.disk("Plaza", Vector3.zero, Config.PlazaOuter, 0.2, Color3.fromRGB(205, 180, 140), Enum.Material.Cobblestone, root)
	-- 얕은 물 띠 + 파도 거품 (섬 가장자리)
	Build.disk("Shallow", Vector3.zero, Config.IslandRadius + 70, -2.45, Color3.fromRGB(95, 215, 215), Enum.Material.SmoothPlastic, root).CanCollide = false
	local foam = Build.disk("Foam", Vector3.zero, Config.IslandRadius + 10, -2.3, Color3.fromRGB(245, 250, 250), Enum.Material.SmoothPlastic, root)
	foam.CanCollide = false
	foam.Transparency = 0.25
	-- 해변 바위: 크기·각도·색을 제각각 (반복 소품 변주)
	local rng = Random.new(11)
	for i = 1, 22 do
		local a = i * (360 / 22) + rng:NextNumber(-6, 6)
		local s = rng:NextNumber(0.6, 1.5)
		local p = Geometry.polar(a, Config.IslandRadius - rng:NextNumber(0, 14), 1.5 * s)
		local g = rng:NextInteger(118, 150)
		part({ Name = "Rock", Size = Vector3.new(14 * s, 7 * s, 11 * s), CFrame = CFrame.new(p) * CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), math.rad(rng:NextNumber(0, 360)), math.rad(rng:NextNumber(-10, 10))), Color = Color3.fromRGB(g, g, g + 8), Material = Enum.Material.Slate, Parent = root })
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
	-- 꼭대기 잎 덮개: 크기·명도가 다른 공을 뭉쳐 둥근 실루엣 (멀리서 보이는 랜드마크)
	local crng = Random.new(5)
	local shades = { Color3.fromRGB(80, 165, 60), LEAF, Color3.fromRGB(150, 220, 95) }
	for i = 1, 26 do
		local a = i * 137.5 -- 황금각으로 고르게 퍼뜨림
		local r = 25 + crng:NextNumber(0, 105)
		local d = crng:NextNumber(55, 90)
		local y = H + 14 + (1 - r / 130) * 40 + crng:NextNumber(-6, 6)
		local shade = shades[if y > H + 40 then 3 elseif y > H + 25 then 2 else 1]
		part({ Name = "Canopy", Shape = Enum.PartType.Ball, Size = Vector3.one * d, CFrame = CFrame.new(Geometry.polar(a, r, y)), Color = shade, Material = Enum.Material.Grass, Parent = root })
	end
	-- 떨어지는 잎 (임시: 기본 파티클 텍스처를 초록으로)
	local leafSrc = part({ Name = "LeafFall", Size = Vector3.new(220, 1, 220), CFrame = CFrame.new(0, H - 5, 0), Transparency = 1, CanCollide = false, CanQuery = false, Parent = root })
	local pe = Instance.new("ParticleEmitter")
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.Rate = 12
	pe.Lifetime = NumberRange.new(14, 20)
	pe.Speed = NumberRange.new(2, 4)
	pe.Acceleration = Vector3.new(1.5, -1.2, 0.8)
	pe.EmissionDirection = Enum.NormalId.Bottom
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-90, 90)
	pe.Size = NumberSequence.new(1.4)
	pe.Color = ColorSequence.new(Color3.fromRGB(150, 220, 90), Color3.fromRGB(230, 210, 90))
	pe.LightEmission = 0.1
	pe.Parent = leafSrc
	-- 줄기 디테일: 이끼 조각과 옹이 (등반 판정에 걸리지 않게 CanQuery 끔)
	local mrng = Random.new(3)
	for i = 1, 40 do
		local a = mrng:NextNumber(0, 360)
		local y = mrng:NextNumber(4, H - 8)
		local p = Geometry.polar(a, R + 0.4, y)
		local look = CFrame.lookAt(p, p + Geometry.polar(a, 1, 0))
		if i % 4 == 0 then
			part({ Name = "Knot", Shape = Enum.PartType.Ball, Size = Vector3.one * mrng:NextNumber(4, 7), CFrame = look, Color = Color3.fromRGB(85, 58, 38), Material = Enum.Material.Wood, CanCollide = false, CanQuery = false, Parent = trunk })
		else
			part({ Name = "Moss", Size = Vector3.new(mrng:NextNumber(4, 10), mrng:NextNumber(3, 8), 0.6), CFrame = look * CFrame.new(0, 0, -0.4) * CFrame.Angles(0, 0, math.rad(mrng:NextNumber(-20, 20))), Color = Color3.fromRGB(95, 150, 70), Material = Enum.Material.Grass, CanCollide = false, CanQuery = false, Parent = trunk })
		end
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

-- 기지 바깥 풀밭(뿌리 벽 바깥 ~ 해변 앞): 나무·덤불·원색 꽃 포인트
local function buildIslandFlora(root)
	local folder = Instance.new("Folder")
	folder.Name = "Flora"
	folder.Parent = root
	local rng = Random.new(21)
	local r0, r1 = Config.WallRootOuter + 20, Config.IslandRadius - 40
	local greens = { Color3.fromRGB(75, 155, 55), Color3.fromRGB(105, 185, 70), Color3.fromRGB(140, 205, 85) }
	local flowers = { Color3.fromRGB(255, 120, 170), Color3.fromRGB(255, 215, 70), Color3.fromRGB(255, 250, 245), Color3.fromRGB(255, 150, 70), Color3.fromRGB(170, 130, 255) }
	-- 작은 나무
	for i = 1, 16 do
		local a = i * (360 / 16) + rng:NextNumber(-8, 8)
		local r = rng:NextNumber(r0, r1)
		local h = rng:NextNumber(16, 28)
		local base = Geometry.polar(a, r, 0)
		part({ Name = "TreeTrunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 3, 3), CFrame = CFrame.new(base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = BARK, Material = Enum.Material.Wood, Parent = folder })
		for k = 1, 3 do
			local off = Vector3.new(rng:NextNumber(-4, 4), h + rng:NextNumber(-2, 4), rng:NextNumber(-4, 4))
			part({ Name = "TreeLeaf", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(10, 16), CFrame = CFrame.new(base + off), Color = greens[rng:NextInteger(1, 3)], Material = Enum.Material.Grass, CanCollide = false, Parent = folder })
		end
	end
	-- 덤불과 그 둘레 꽃
	for i = 1, 40 do
		local a = rng:NextNumber(0, 360)
		local r = rng:NextNumber(r0, r1)
		local d = rng:NextNumber(4, 9)
		local c = Geometry.polar(a, r, d * 0.3)
		part({ Name = "Bush", Shape = Enum.PartType.Ball, Size = Vector3.one * d, CFrame = CFrame.new(c), Color = greens[rng:NextInteger(1, 3)], Material = Enum.Material.Grass, CanCollide = false, Parent = folder })
		if i % 2 == 0 then
			local col = flowers[rng:NextInteger(1, #flowers)]
			for _ = 1, 3 do
				local fp = c + Vector3.new(rng:NextNumber(-d, d), 0, rng:NextNumber(-d, d))
				part({ Name = "Flower", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.4, CFrame = CFrame.new(fp.X, 0.8, fp.Z), Color = col, Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, Parent = folder })
			end
		end
	end
end

-- 수평선 배경: 먼 섬과 산 실루엣 (대기 안개에 흐려져 깊이감을 줌)
local function buildHorizon(root)
	local folder = Instance.new("Folder")
	folder.Name = "Horizon"
	folder.Parent = root
	local rng = Random.new(31)
	for i = 1, 9 do
		local a = i * 40 + rng:NextNumber(-12, 12)
		local r = rng:NextNumber(1050, 1350)
		local c = Geometry.polar(a, r, 0)
		local w = rng:NextNumber(120, 220)
		part({ Name = "FarIsland", Shape = Enum.PartType.Ball, Size = Vector3.one * w, CFrame = CFrame.new(c - Vector3.new(0, w * 0.38, 0)), Color = Color3.fromRGB(90, 160, 85), Material = Enum.Material.Grass, CanCollide = false, CanQuery = false, Parent = folder })
		-- 45도 돌린 블록 = 삼각형 산
		for k = 1, rng:NextInteger(1, 2) do
			local L = rng:NextNumber(90, 170)
			local mc = c + Geometry.polar(a + 90, rng:NextNumber(-w / 3, w / 3), 0)
			part({ Name = "FarPeak", Size = Vector3.new(L, L, rng:NextNumber(60, 110)), CFrame = CFrame.lookAt(mc, Vector3.zero) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(45)), Color = Color3.fromRGB(110, 135, 125), Material = Enum.Material.Rock, CanCollide = false, CanQuery = false, Parent = folder })
		end
	end
end

local function ensure(className, name)
	local o = Lighting:FindFirstChild(name) or Instance.new(className)
	o.Name = name
	o.Parent = Lighting
	return o
end

-- 조명: 따뜻한 오후 + 연보라 그늘 + 숲색 대기 (Roblox 공식 튜토리얼 방식, 수치는 이 맵에 맞춘 시작값)
local function setupLighting()
	Lighting.ClockTime = 15.5
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(95, 90, 115)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 140, 175)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 232, 200)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.GlobalShadows = true
	local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atm.Density = 0.3
	atm.Offset = 0.25
	atm.Haze = 1.2
	atm.Glare = 0.3
	atm.Color = Color3.fromRGB(195, 225, 235)
	atm.Decay = Color3.fromRGB(120, 150, 130)
	atm.Parent = Lighting
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.SunAngularSize = 14
	sky.Parent = Lighting
	local cc = ensure("ColorCorrectionEffect", "WTColor")
	cc.Saturation = 0.15
	cc.Contrast = 0.08
	cc.Brightness = 0.02
	cc.TintColor = Color3.fromRGB(255, 250, 240)
	local bloom = ensure("BloomEffect", "WTBloom")
	bloom.Intensity = 0.6
	bloom.Size = 24
	bloom.Threshold = 1.6
	local rays = ensure("SunRaysEffect", "WTSunRays")
	rays.Intensity = 0.06
	rays.Spread = 0.6
	-- 움직이는 구름
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Color = Color3.fromRGB(255, 252, 245)
		clouds.Parent = terrain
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
	-- 장식은 실패해도 게임 진행을 막지 않게 따로 보호
	for _, deco in { buildIslandFlora, buildHorizon, Decor.build } do
		local ok, err = pcall(deco, root)
		if not ok then
			warn("[WT 장식 오류]", err)
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(0, 0.5, Config.PlazaOuter - 20)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Transparency = 0.5
	spawn.Parent = root

	local ok, err = pcall(setupLighting)
	if not ok then
		warn("[WT 조명 오류]", err)
	end

	WorldBuilder.Root = root
	WorldBuilder.Bases = bases
	return root, bases
end

return WorldBuilder
