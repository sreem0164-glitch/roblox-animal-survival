-- 나무 생성과 벌목
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ResourceConfig = require(ReplicatedStorage.Shared.Config.ResourceConfig)
local Build = require(script.Parent.Parent.Util.Build)
local RateLimit = require(script.Parent.Parent.Util.RateLimit)
local InventoryService = require(script.Parent.InventoryService)
local NotifyService = require(script.Parent.NotifyService)

local ResourceService = {}

local TRUNK_COLOR = Color3.fromRGB(105, 70, 45)
local LEAF_COLOR = Color3.fromRGB(75, 151, 75)
local TRUNK_WIDTH = 2.2

-- 나무 모델을 만든다. choppable=false면 정찰 나무(벨 수 없음)
function ResourceService.makeTree(parent: Instance, position: Vector3, height: number, choppable: boolean): Model
	local model = Instance.new("Model")
	model.Name = if choppable then "Tree" else "ScoutTree"

	local trunk = Build.part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, TRUNK_WIDTH, TRUNK_WIDTH),
		-- 원기둥은 X축 방향이라 세우려면 Z축으로 90도 돌린다
		CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = TRUNK_COLOR,
		Material = Enum.Material.Wood,
		Parent = model,
	})

	Build.part({
		Name = "Leaves",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 8,
		CFrame = CFrame.new(position + Vector3.new(0, height + 1.5, 0)),
		Color = if choppable then LEAF_COLOR else Color3.fromRGB(56, 120, 60),
		Material = Enum.Material.Grass,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})

	model.PrimaryPart = trunk
	model.Parent = parent
	return model
end

local chopLimit = RateLimit.new(ResourceConfig.Tree.ChopCooldown)

local function setFelled(model: Model, felled: boolean)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = if felled then 1 else 0
			if part.Name == "Trunk" then
				part.CanCollide = not felled
				part.CanQuery = not felled
			end
		end
	end
end

local function makeChoppable(model: Model)
	local cfg = ResourceConfig.Tree
	local trunk = model.PrimaryPart :: BasePart
	model:SetAttribute("Hits", 0)

	local prompt = Build.prompt(trunk, "나무 베기", "나무", Enum.KeyCode.E, Enum.KeyCode.ButtonX, cfg.ChopHoldSeconds, 10)

	prompt.Triggered:Connect(function(player: Player)
		if not chopLimit:allow(player) then
			return
		end
		if not Build.aliveRoot(player) then
			return
		end
		if model:GetAttribute("Felled") then
			return
		end
		if InventoryService.space(player) <= 0 then
			NotifyService.player(player, "가방이 가득 찼다. 상자에 나무를 넣어라", "warn")
			return
		end

		InventoryService.addWood(player, cfg.WoodPerHit)
		local hits = (model:GetAttribute("Hits") or 0) + 1
		model:SetAttribute("Hits", hits)

		if hits >= cfg.HitsToFell then
			model:SetAttribute("Felled", true)
			prompt.Enabled = false
			setFelled(model, true)
			task.delay(cfg.RespawnSeconds, function()
				if model.Parent then
					model:SetAttribute("Hits", 0)
					model:SetAttribute("Felled", false)
					setFelled(model, false)
					prompt.Enabled = true
				end
			end)
		end
	end)
end

-- 기지·통로·스폰을 피해서 벨 수 있는 나무를 흩어 놓는다
function ResourceService.init(map)
	local cfg = ResourceConfig.Tree
	local rng = Random.new(cfg.Seed)
	local placed: { Vector3 } = {}

	local function tooClose(pos: Vector3): boolean
		for _, p in placed do
			if (p - pos).Magnitude < 9 then
				return true
			end
		end
		for _, p in map.avoidPoints do
			if (p - pos).Magnitude < 10 then
				return true
			end
		end
		return false
	end

	local attempts = 0
	while #placed < cfg.Count and attempts < 500 do
		attempts += 1
		local angle = rng:NextNumber(0, math.pi * 2)
		local radius = rng:NextNumber(32, 95)
		local pos = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		-- 기지(가운데)와 원숭이 요새(북쪽) 사이 통로는 비워 둔다
		local inCorridor = math.abs(pos.X) < 16 and pos.Z < 5
		if not inCorridor and not tooClose(pos) then
			table.insert(placed, pos)
			local model = ResourceService.makeTree(map.trees, pos, cfg.Height, true)
			makeChoppable(model)
		end
	end
end

return ResourceService
