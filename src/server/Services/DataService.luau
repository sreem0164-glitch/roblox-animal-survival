-- 플레이어 데이터 불러오기/저장 (DataStore + 간단한 세션 잠금)
-- Studio에서 API 접근이 꺼져 있거나 저장소 오류가 나면 "저장 안 됨" 모드로 진행하고 알린다.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)
local Econ = require(game:GetService("ReplicatedStorage").Shared.Config.EconomyConfig)

local DataService = {}

local SCHEMA = 1
local cfg = GameConfig.Save

local store: DataStore? = nil
local storeError: string? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(cfg.DataStoreName)
	end)
	if ok then
		store = result
	else
		storeError = tostring(result)
	end
end

local profiles: { [Player]: any } = {}
local saveable: { [Player]: boolean } = {}
local loaded = Instance.new("BindableEvent")

local function default()
	return {
		v = SCHEMA,
		coins = 0,
		agility = 0,
		trainLevel = 0,
		facility = 0, -- 지은 최고 서식지 시설 단계 (0 = 숲, 기본 제공)
		rebirths = 0,
		bananas = Econ.BananaStart,
		monkeys = {}, -- { id, biome, species, rarity, weight, mutation, personality }
		nextId = 1,
		playSeconds = 0,
		visited = { Forest = true },
		flags = {},
		stats = { caught = 0, failed = 0 },
	}
end

-- 저장된 데이터에 빠진 필드를 기본값으로 채운다 (스키마 변경 대비)
local function reconcile(data)
	local d = default()
	for k, v in d do
		if data[k] == nil then
			data[k] = v
		end
	end
	data.v = SCHEMA
	return data
end

local function keyFor(player: Player): string
	return "p_" .. player.UserId
end

local function copyForSave(data)
	return HttpService:JSONDecode(HttpService:JSONEncode(data))
end

local function tryLoad(player: Player): (boolean, any)
	if not store then
		return false, storeError
	end
	local jobId = game.JobId
	local now = os.time()
	local result = nil
	local lockedByOther = false
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(keyFor(player), function(old)
			if old and old.lock and old.lock.job ~= jobId and now - (old.lock.t or 0) < cfg.LockTimeoutSeconds then
				lockedByOther = true
				return nil -- 다른 서버가 사용 중: 쓰지 않는다
			end
			local data = reconcile(old or default())
			data.lock = { job = jobId, t = now }
			result = data
			return data
		end)
	end)
	if not ok then
		return false, tostring(err)
	end
	if lockedByOther then
		return false, "locked"
	end
	return true, result
end

function DataService.load(player: Player)
	local data = nil
	local reason = nil
	for attempt = 1, cfg.LoadRetries do
		local ok, res = tryLoad(player)
		if ok then
			data = res
			break
		end
		reason = res
		if not store then
			break
		end
		task.wait(if res == "locked" then 6 else 2)
		if player.Parent ~= Players then
			return nil
		end
	end
	if data then
		data.lock = nil
		saveable[player] = true
	else
		data = default()
		saveable[player] = false
		warn(("[DataService] %s 데이터 불러오기 실패, 저장 안 됨 모드: %s"):format(player.Name, tostring(reason)))
	end
	profiles[player] = data
	player:SetAttribute("SaveEnabled", saveable[player])
	loaded:Fire(player)
	return data
end

function DataService.get(player: Player)
	return profiles[player]
end

function DataService.isSaveable(player: Player): boolean
	return saveable[player] == true
end

function DataService.save(player: Player, release: boolean?): boolean
	local data = profiles[player]
	if not data or not saveable[player] or not store then
		return false
	end
	local snapshot = copyForSave(data)
	local jobId = game.JobId
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(keyFor(player), function(old)
			if old and old.lock and old.lock.job ~= jobId then
				return nil -- 다른 서버가 잠금을 가져갔다: 덮어쓰지 않는다
			end
			snapshot.lock = if release then nil else { job = jobId, t = os.time() }
			return snapshot
		end)
	end)
	if not ok then
		warn("[DataService] 저장 실패:", player.Name, err)
	end
	return ok
end

function DataService.newMonkeyId(player: Player): string
	local data = profiles[player]
	local id = ("m%d_%d"):format(player.UserId, data.nextId)
	data.nextId += 1
	return id
end

function DataService.release(player: Player)
	DataService.save(player, true)
	profiles[player] = nil
	saveable[player] = nil
end

function DataService.init()
	task.spawn(function()
		while true do
			task.wait(cfg.AutoSaveSeconds)
			for player in profiles do
				task.spawn(DataService.save, player, false)
			end
		end
	end)
	game:BindToClose(function()
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				DataService.save(player, true)
				pending -= 1
			end)
		end
		local t0 = os.clock()
		while pending > 0 and os.clock() - t0 < 25 do
			task.wait(0.2)
		end
	end)
end

DataService.Loaded = loaded.Event

return DataService
