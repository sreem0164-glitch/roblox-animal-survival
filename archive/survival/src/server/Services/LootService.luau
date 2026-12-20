-- 원숭이가 잡혔을 때 떨어뜨리는 나무 자루
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Build = require(script.Parent.Parent.Util.Build)
local RateLimit = require(script.Parent.Parent.Util.RateLimit)
local InventoryService = require(script.Parent.InventoryService)
local NotifyService = require(script.Parent.NotifyService)

local LootService = {}

local lootFolder: Instance
local stashRef
local limiter = RateLimit.new(0.25)

function LootService.init(map, stash)
	lootFolder = map.loot
	stashRef = stash
end

function LootService.folder(): Instance
	return lootFolder
end

function LootService.drop(position: Vector3, amount: number)
	if amount <= 0 then
		return
	end

	-- 바닥 높이 찾기 (원숭이가 벽 위에서 잡혀도 자루는 바닥에 떨어진다)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { lootFolder }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -80, 0), params)
	local groundY = if hit then hit.Position.Y else 0

	local bag = Build.part({
		Name = "LootBag",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 1.8,
		CFrame = CFrame.new(position.X, groundY + 0.9, position.Z),
		Color = Color3.fromRGB(196, 160, 110),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
		Parent = lootFolder,
	})

	local remaining = amount
	local label = Build.label(bag, 2, 100, 30, 80)
	local function refresh()
		bag:SetAttribute("Wood", remaining)
		label.Text = ("🪵 %d"):format(remaining)
	end
	refresh()

	local prompt = Build.prompt(bag, "주워 담기", "떨어진 나무", Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0, 10)
	prompt.Triggered:Connect(function(player: Player)
		if not limiter:allow(player) or not Build.aliveRoot(player) then
			return
		end
		if remaining <= 0 then
			return
		end
		local given = InventoryService.addWood(player, remaining)
		if given <= 0 then
			NotifyService.player(player, "가방이 가득 찼다", "warn")
			return
		end
		remaining -= given
		if remaining <= 0 then
			bag:Destroy()
		else
			refresh()
		end
	end)

	task.delay(GameConfig.Loot.Lifetime, function()
		if bag.Parent and remaining > 0 then
			stashRef.add(remaining)
			remaining = 0
			bag:Destroy()
			NotifyService.all("주인 없는 나무를 원숭이가 요새로 가져갔다", "warn")
		end
	end)
end

return LootService
