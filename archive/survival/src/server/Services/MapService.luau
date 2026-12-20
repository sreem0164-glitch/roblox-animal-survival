-- 테스트용 숲 맵을 코드로 만든다 (Studio에서 따로 맵을 만들 필요 없음)
local ResourceService = require(script.Parent.ResourceService)
local Build = require(script.Parent.Parent.Util.Build)

local MapService = {}

local BASE_CENTER = Vector3.new(0, 0, 0)
local HIDEOUT = Vector3.new(0, 0, -100) -- 원숭이 요새 (북쪽)
local SPAWN = Vector3.new(0, 0, 30) -- 플레이어 시작 지점 (남쪽)
local SCOUT_TREE_POSITIONS = {
	Vector3.new(-24, 0, -22),
	Vector3.new(24, 0, -22),
}

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

function MapService.build()
	-- 기본 템플릿의 Baseplate·SpawnLocation은 지운다 (상자 위치와 겹친다)
	for _, child in workspace:GetChildren() do
		if child.Name == "Baseplate" or child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end

	local root = folder("Map", workspace)

	Build.part({
		Name = "Ground",
		Size = Vector3.new(320, 1, 320),
		CFrame = CFrame.new(0, -0.5, 0),
		Color = Color3.fromRGB(106, 156, 82),
		Material = Enum.Material.Grass,
		Parent = root,
	})

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlayerSpawn"
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(SPAWN + Vector3.new(0, 0.5, 0))
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(200, 200, 200)
	spawn.Material = Enum.Material.Slate
	spawn.Parent = root

	local map = {
		root = root,
		trees = folder("Trees", root),
		scoutTreesFolder = folder("ScoutTrees", root),
		buildings = folder("Buildings", root),
		storage = folder("Storage", root),
		loot = folder("Loot", root),
		animals = folder("Animals", root),
		baseCenter = BASE_CENTER,
		hideout = HIDEOUT,
		spawn = SPAWN,
		scoutTrees = {},
		avoidPoints = { BASE_CENTER, SPAWN, HIDEOUT },
	}

	-- 원숭이 요새 (장식 + 표지판). 훔친 나무 보관함은 StorageService가 만든다.
	local fortColor = Color3.fromRGB(120, 85, 50)
	Build.part({
		Name = "FortFloor",
		Size = Vector3.new(18, 1, 8),
		CFrame = CFrame.new(HIDEOUT + Vector3.new(0, 5, -10)),
		Color = fortColor,
		Material = Enum.Material.WoodPlanks,
		Parent = root,
	})
	for _, x in { -8, 8 } do
		for _, z in { -7, -13 } do
			Build.part({
				Name = "FortPost",
				Size = Vector3.new(1, 5, 1),
				CFrame = CFrame.new(HIDEOUT + Vector3.new(x, 2.5, z)),
				Color = fortColor,
				Material = Enum.Material.Wood,
				Parent = root,
			})
		end
	end
	local sign = Build.part({
		Name = "FortSign",
		Size = Vector3.new(6, 2, 0.4),
		CFrame = CFrame.new(HIDEOUT + Vector3.new(0, 7, -6)),
		Color = fortColor,
		Material = Enum.Material.WoodPlanks,
		Parent = root,
	})
	Build.label(sign, 2, 220, 40, 150).Text = "🐒 원숭이 요새"

	-- 정찰 나무: 원숭이가 올라가서 기지를 지켜보는 나무 (벨 수 없음)
	for _, pos in SCOUT_TREE_POSITIONS do
		local tree = ResourceService.makeTree(map.scoutTreesFolder, pos, 11, false)
		local towardBase = Vector3.new(BASE_CENTER.X - pos.X, 0, BASE_CENTER.Z - pos.Z).Unit
		table.insert(map.scoutTrees, {
			model = tree,
			trunkPosition = pos,
			perchBase = pos + towardBase * 1.9, -- 줄기 옆, 기지 쪽
		})
		table.insert(map.avoidPoints, pos)
	end

	return map
end

return MapService
