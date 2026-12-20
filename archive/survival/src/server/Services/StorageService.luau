-- 보관 상자(기지)와 원숭이 요새 보관함
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Build = require(script.Parent.Parent.Util.Build)
local RateLimit = require(script.Parent.Parent.Util.RateLimit)
local InventoryService = require(script.Parent.InventoryService)
local NotifyService = require(script.Parent.NotifyService)

local StorageService = {}

export type Storage = {
	model: Model,
	box: BasePart,
	position: Vector3,
	getWood: () -> number,
	add: (number) -> number,
	take: (number) -> number,
}

local limiter = RateLimit.new(0.25)

local function createStorage(parent: Instance, name: string, title: string, position: Vector3, color: Color3, max: number): Storage
	local model = Instance.new("Model")
	model.Name = name

	local box = Build.part({
		Name = "Box",
		Size = Vector3.new(4, 2.4, 3),
		CFrame = CFrame.new(position + Vector3.new(0, 1.2, 0)),
		Color = color,
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	Build.part({
		Name = "Lid",
		Size = Vector3.new(4.3, 0.5, 3.3),
		CFrame = CFrame.new(position + Vector3.new(0, 2.65, 0)),
		Color = color:Lerp(Color3.new(0, 0, 0), 0.3),
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	model.PrimaryPart = box
	model.Parent = parent

	local label = Build.label(box, 3.2, 200, 50, 90)

	local wood = 0
	local function refresh()
		model:SetAttribute("Wood", wood)
		label.Text = ("%s\n🪵 %d"):format(title, wood)
	end

	local storage = {
		model = model,
		box = box,
		position = position,
	}
	function storage.getWood(): number
		return wood
	end
	function storage.add(amount: number): number
		local added = math.clamp(math.floor(amount), 0, max - wood)
		wood += added
		refresh()
		return added
	end
	function storage.take(amount: number): number
		local taken = math.clamp(math.floor(amount), 0, wood)
		wood -= taken
		refresh()
		return taken
	end

	refresh()
	return storage :: Storage
end

-- 상자에서 꺼내기 (가방 남은 칸만큼만)
local function withdraw(player: Player, storage: Storage, amount: number)
	local space = InventoryService.space(player)
	if space <= 0 then
		NotifyService.player(player, "가방이 가득 찼다", "warn")
		return
	end
	if storage.getWood() <= 0 then
		NotifyService.player(player, "비어 있다", "info")
		return
	end
	local taken = storage.take(math.min(amount, space))
	InventoryService.addWood(player, taken)
end

function StorageService.init(map): (Storage, Storage)
	local cfg = GameConfig.Storage

	-- 기지 보관 상자
	local chest = createStorage(map.storage, "BaseChest", "보관 상자", map.baseCenter, Color3.fromRGB(170, 120, 70), cfg.ChestMax)

	local deposit = Build.prompt(chest.box, "나무 넣기", "보관 상자", Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0, 10)
	deposit.Triggered:Connect(function(player: Player)
		if not limiter:allow(player) or not Build.aliveRoot(player) then
			return
		end
		local have = InventoryService.getWood(player)
		if have <= 0 then
			NotifyService.player(player, "넣을 나무가 없다", "info")
			return
		end
		local want = math.min(cfg.TransferAmount, have)
		local added = chest.add(want)
		if added <= 0 then
			NotifyService.player(player, "상자가 가득 찼다", "warn")
			return
		end
		InventoryService.removeWood(player, added)
	end)

	local take = Build.prompt(chest.box, "나무 꺼내기", "보관 상자", Enum.KeyCode.F, Enum.KeyCode.ButtonY, 0, 10)
	take.Triggered:Connect(function(player: Player)
		if limiter:allow(player) and Build.aliveRoot(player) then
			withdraw(player, chest, cfg.TransferAmount)
		end
	end)

	-- 원숭이 요새 보관함: 원숭이가 가져간 나무가 쌓인다. 가서 되찾을 수 있다.
	local stashPos = map.hideout + Vector3.new(0, 0, -4)
	local stash = createStorage(map.storage, "MonkeyStash", "🐒 훔쳐 간 나무", stashPos, Color3.fromRGB(110, 80, 50), cfg.StashMax)

	local reclaim = Build.prompt(stash.box, "되찾기", "원숭이 보관함", Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0.8, 10)
	reclaim.Triggered:Connect(function(player: Player)
		if limiter:allow(player) and Build.aliveRoot(player) then
			withdraw(player, stash, stash.getWood())
		end
	end)

	return chest, stash
end

return StorageService
