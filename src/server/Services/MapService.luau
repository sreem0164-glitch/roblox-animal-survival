-- 맵 생성: 땅, 광장, 기지 고리, 순환로, 서식지(숲·늪), 서식지로 가는 길
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Biomes = require(Shared.Config.BiomeConfig)
local Build = require(script.Parent.Parent.Util.Build)

local MapService = {}

MapService.Folder = nil :: Folder?
MapService.BiomeFolders = {} :: { [string]: Folder }

local rng = Random.new(20261220)

local function tree(parent: Instance, pos: Vector3, scale: number, leafColor: Color3)
	local h = 10 * scale
	Build.part({ Name = "Trunk", Size = Vector3.new(1.6, h, 1.6) * Vector3.new(scale, 1, scale), CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)), Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood, Parent = parent })
	Build.part({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.one * 8 * scale, CFrame = CFrame.new(pos + Vector3.new(0, h + 2 * scale, 0)), Color = leafColor, Material = Enum.Material.Grass, CanCollide = false, Parent = parent })
end

local function mangrove(parent: Instance, pos: Vector3, scale: number)
	local h = 8 * scale
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3
		local off = Vector3.new(math.cos(a), 0, math.sin(a)) * 1.6 * scale
		Build.part({ Name = "Root", Size = Vector3.new(0.6, 3 * scale, 0.6), CFrame = CFrame.lookAt(pos + off * 0.5 + Vector3.new(0, 1.5 * scale, 0), pos + Vector3.new(0, 3 * scale, 0)) * CFrame.Angles(math.rad(90), 0, 0), Color = Color3.fromRGB(90, 70, 50), Material = Enum.Material.Wood, CanCollide = false, Parent = parent })
	end
	Build.part({ Name = "Trunk", Size = Vector3.new(1.2, h, 1.2), CFrame = CFrame.new(pos + Vector3.new(0, h / 2 + 2, 0)), Color = Color3.fromRGB(95, 75, 55), Material = Enum.Material.Wood, Parent = parent })
	Build.part({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(9, 5, 9) * scale, CFrame = CFrame.new(pos + Vector3.new(0, h + 3, 0)), Color = Color3.fromRGB(60, 100, 50), Material = Enum.Material.Grass, CanCollide = false, Parent = parent })
end

-- 원점에서 서식지 방향 단위벡터
function MapService.biomeDir(biome): Vector3
	return Build.flat(biome.Center).Unit
end

function MapService.entrance(biome): Vector3
	return biome.Center - MapService.biomeDir(biome) * biome.Radius
end

-- 둥지(원숭이 생성 구역) 중심: 입구 반대편
function MapService.nestCenter(biome): Vector3
	return biome.Center + MapService.biomeDir(biome) * (biome.Radius * 0.45)
end

function MapService.inBiome(biome, pos: Vector3, extra: number?): boolean
	return (Build.flat(pos) - Build.flat(biome.Center)).Magnitude <= biome.Radius + (extra or 0)
end

function MapService.inHub(pos: Vector3): boolean
	return Build.flat(pos).Magnitude <= GameConfig.HubRadius
end

-- 위치가 어떤 구역(물/진흙) 안인가
function MapService.patchAt(biome, pos: Vector3): string?
	for _, p in biome.Patches do
		local c = biome.Center + Vector3.new(p.X, 0, p.Z)
		if (Build.flat(pos) - Build.flat(c)).Magnitude <= p.R then
			return p.Kind
		end
	end
	return nil
end

local function buildBiome(root: Folder, biome)
	local f = Instance.new("Folder")
	f.Name = biome.Id
	f.Parent = root
	MapService.BiomeFolders[biome.Id] = f

	Build.disk("Ground", biome.Center, biome.Radius, 0.3, biome.GroundColor, Enum.Material.Grass, f)
	-- 경계 표시: 둘레의 작은 돌
	for i = 1, 36 do
		local a = i / 36 * math.pi * 2
		local p = biome.Center + Vector3.new(math.cos(a), 0, math.sin(a)) * biome.Radius
		Build.part({ Name = "Edge", Size = Vector3.new(2, 1.2, 2), CFrame = CFrame.new(p + Vector3.new(0, 0.6, 0)), Color = Color3.fromRGB(120, 115, 105), Material = Enum.Material.Slate, Parent = f })
	end

	for _, p in biome.Patches do
		local c = biome.Center + Vector3.new(p.X, 0, p.Z)
		if p.Kind == "Water" then
			local w = Build.disk("Water", c, p.R, 0.45, Color3.fromRGB(60, 120, 170), Enum.Material.Glass, f)
			w.Transparency = 0.25
			w.CanCollide = false
		else
			Build.disk("Mud", c, p.R, 0.4, Color3.fromRGB(95, 70, 45), Enum.Material.Mud, f)
		end
	end

	local nest = MapService.nestCenter(biome)
	-- 둥지 표시: 통나무 고리
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		local p = nest + Vector3.new(math.cos(a), 0, math.sin(a)) * 30
		Build.part({ Name = "NestLog", Size = Vector3.new(5, 1.2, 1.2), CFrame = CFrame.lookAt(p + Vector3.new(0, 0.6, 0), nest + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(120, 85, 50), Material = Enum.Material.Wood, CanCollide = false, Parent = f })
	end

	-- 나무: 둥지와 입구 통로를 피해서
	local entrance = MapService.entrance(biome)
	local placed = 0
	local tries = 0
	while placed < biome.Trees and tries < 400 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = math.sqrt(rng:NextNumber()) * (biome.Radius - 6)
		local p = biome.Center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local nearNest = (p - nest).Magnitude < 34
		local nearPath = (p - entrance).Magnitude < 22
		local inWater = MapService.patchAt(biome, p) == "Water"
		if not nearNest and not nearPath and not inWater then
			placed += 1
			if biome.Id == "Swamp" then
				mangrove(f, p, rng:NextNumber(0.9, 1.3))
			else
				tree(f, p, rng:NextNumber(0.8, 1.3), Color3.fromRGB(70, rng:Integer(130, 170), 50))
			end
		end
	end

	Build.sign(CFrame.lookAt(entrance + MapService.biomeDir(biome) * -6, entrance), ("%s\n수호자: %s"):format(biome.Name, biome.Guardian.Name), f, 16)
end

local function buildPath(root: Folder, biome)
	local dir = MapService.biomeDir(biome)
	local a = dir * (GameConfig.HubRadius - 30)
	local b = MapService.entrance(biome)
	local len = (b - a).Magnitude
	local mid = (a + b) / 2
	Build.part({ Name = "Path_" .. biome.Id, Size = Vector3.new(16, 0.2, len), CFrame = CFrame.lookAt(Vector3.new(mid.X, 0.15, mid.Z), Vector3.new(b.X, 0.15, b.Z)), Color = Color3.fromRGB(170, 140, 95), Material = Enum.Material.Ground, Parent = root })
	-- 기지 구역 경계 아치
	local gate = dir * GameConfig.HubRadius
	local cf = CFrame.lookAt(Vector3.new(gate.X, 0, gate.Z), Vector3.new(0, 0, 0))
	for _, x in { -9, 9 } do
		Build.part({ Name = "GatePost", Size = Vector3.new(1.5, 10, 1.5), CFrame = cf * CFrame.new(x, 5, 0), Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood, Parent = root })
	end
	Build.sign(cf * CFrame.new(0, 4, 0), ("← 기지 구역 (속도 %d) | 야생 →\n%s"):format(GameConfig.HubWalkSpeed, biome.Name), root, 18)
end

function MapService.init()
	-- 기본 템플릿의 Baseplate / SpawnLocation 제거
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = Workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end

	local root = Instance.new("Folder")
	root.Name = "Map"
	root.Parent = Workspace
	MapService.Folder = root

	local G = GameConfig.GroundSize
	Build.part({ Name = "Ground", Size = Vector3.new(G, 2, G), CFrame = CFrame.new(0, -1, 0), Color = Color3.fromRGB(100, 160, 75), Material = Enum.Material.Grass, Parent = root })
	Build.disk("RingRoad", Vector3.zero, GameConfig.HubRadius - 20, 0.08, Color3.fromRGB(180, 160, 120), Enum.Material.Ground, root)
	Build.disk("Lawn", Vector3.zero, GameConfig.HubRadius - 40, 0.12, Color3.fromRGB(110, 175, 80), Enum.Material.Grass, root)
	Build.disk("Plaza", Vector3.zero, GameConfig.PlazaRadius, 0.18, Color3.fromRGB(200, 195, 180), Enum.Material.Cobblestone, root)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, 0.5, 0)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 210, 90)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Parent = root

	Build.sign(CFrame.lookAt(Vector3.new(0, 0, -14), Vector3.new(0, 0, 0)), GameConfig.Title .. "\n" .. GameConfig.Version, root, 20)

	for _, biome in Biomes do
		buildPath(root, biome)
		buildBiome(root, biome)
	end

	Lighting.ClockTime = 14
	Lighting.Brightness = 2
end

return MapService
