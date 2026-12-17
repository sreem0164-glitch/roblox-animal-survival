-- 플레이어 인벤토리 (0.1에서는 나무만)
-- 값은 서버만 바꾸고, Player Attribute로 클라이언트에 자동 복제된다.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local InventoryService = {}

local MAX = GameConfig.Inventory.MaxWood

local function setup(player: Player)
	player:SetAttribute("Wood", 0)
	player:SetAttribute("MaxWood", MAX)
end

function InventoryService.init()
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
end

function InventoryService.getWood(player: Player): number
	return player:GetAttribute("Wood") or 0
end

function InventoryService.space(player: Player): number
	return MAX - InventoryService.getWood(player)
end

-- 실제로 넣은 양을 돌려준다 (가방이 차면 일부만 들어간다)
function InventoryService.addWood(player: Player, amount: number): number
	local added = math.clamp(math.floor(amount), 0, InventoryService.space(player))
	if added > 0 then
		player:SetAttribute("Wood", InventoryService.getWood(player) + added)
	end
	return added
end

-- 실제로 뺀 양을 돌려준다
function InventoryService.removeWood(player: Player, amount: number): number
	local have = InventoryService.getWood(player)
	local removed = math.clamp(math.floor(amount), 0, have)
	if removed > 0 then
		player:SetAttribute("Wood", have - removed)
	end
	return removed
end

return InventoryService
