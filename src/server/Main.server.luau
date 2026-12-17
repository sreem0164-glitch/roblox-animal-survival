-- Prototype 0.1 서버 진입점
local RunService = game:GetService("RunService")

local Services = script.Parent.Services
local NotifyService = require(Services.NotifyService)
local InventoryService = require(Services.InventoryService)
local MapService = require(Services.MapService)
local ResourceService = require(Services.ResourceService)
local BuildingService = require(Services.BuildingService)
local StorageService = require(Services.StorageService)
local LootService = require(Services.LootService)
local MonkeyAI = require(script.Parent.AI.MonkeyAI)

NotifyService.init()
InventoryService.init()

local map = MapService.build()
ResourceService.init(map)
BuildingService.init(map)
local chest, stash = StorageService.init(map)
LootService.init(map, stash)

local monkey = MonkeyAI.new({
	parent = map.animals,
	hideout = map.hideout,
	scoutTrees = map.scoutTrees,
	chest = chest,
	stash = stash,
	loot = LootService,
	notify = NotifyService,
})

-- 원숭이 AI 갱신. 오류가 나도 서버 전체가 멈추지 않게 하고, 경고는 2초에 한 번만 찍는다.
local lastWarn = 0
RunService.Heartbeat:Connect(function(dt)
	local ok, err = pcall(monkey.update, monkey, dt)
	if not ok and os.clock() - lastWarn > 2 then
		lastWarn = os.clock()
		warn("[MonkeyAI] " .. tostring(err))
	end
end)

print("[NoHumansAllowed] Prototype 0.1 server ready")
