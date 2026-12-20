-- 야생 원숭이 생성·재생성·소멸. 원숭이 능력치(등급·크기·돌연변이·성격)는 생성 순간 서버가 뽑는다.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Biomes = require(Shared.Config.BiomeConfig)
local MonkeyConfig = require(Shared.Config.MonkeyConfig)
local Format = require(Shared.Format)

local MonkeyModel = require(script.Parent.Parent.Models.MonkeyModel)
local MapService = require(script.Parent.MapService)
local Remotes = require(script.Parent.Remotes)

local WildService = {}

local rng = Random.new()
local state: { [string]: any } = {} -- biomeId → { points = {...}, active = {entry} }
local onPickup: ((Player, any) -> ())? = nil

WildService.State = state

function WildService.setPickupHandler(fn)
	onPickup = fn
end

local function gaussian(): number
	local u1 = math.max(rng:NextNumber(), 1e-9)
	local u2 = rng:NextNumber()
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

function WildService.roll(biomeId: string)
	local x = rng:NextNumber()
	local acc = 0
	local rarity = 1
	for i, r in MonkeyConfig.Rarities do
		acc += r.Chance
		if x < acc then
			rarity = i
			break
		end
	end
	local weight = math.clamp(math.exp(gaussian() * MonkeyConfig.WeightSigma), MonkeyConfig.WeightMin, MonkeyConfig.WeightMax)
	weight = math.floor(weight * 100 + 0.5) / 100
	local mutation = 0
	local y = rng:NextNumber()
	acc = 0
	-- 희귀한 것부터 검사
	for i = #MonkeyConfig.Mutations, 1, -1 do
		acc += MonkeyConfig.Mutations[i].Chance
		if y < acc then
			mutation = i
			break
		end
	end
	local totalW = 0
	for _, p in MonkeyConfig.Personalities do
		totalW += p.Weight
	end
	local pick = rng:NextNumber() * totalW
	local personality = "Calm"
	for key, p in MonkeyConfig.Personalities do
		pick -= p.Weight
		if pick <= 0 then
			personality = key
			break
		end
	end
	local speciesList = MonkeyConfig.Species[biomeId]
	return {
		biome = biomeId,
		species = rng:NextInteger(1, #speciesList),
		rarity = rarity,
		weight = weight,
		mutation = mutation,
		personality = personality,
	}
end

function WildService.describe(record): (string, Color3)
	local rarity = MonkeyConfig.Rarities[record.rarity]
	local species = MonkeyConfig.Species[record.biome][record.species]
	local mutation = MonkeyConfig.Mutations[record.mutation]
	local pers = MonkeyConfig.Personalities[record.personality]
	return ("%s%s · %s\n%s · %s"):format(
		mutation and (mutation.Name .. " ") or "",
		rarity.Name,
		species.Name,
		Format.kg(record.weight, species.BaseKg),
		pers.Name
	), rarity.Color
end

local function makeModel(biome, record, point)
	local folder = MapService.BiomeFolders[biome.Id]
	local species = MonkeyConfig.Species[biome.Id][record.species]
	local rarity = MonkeyConfig.Rarities[record.rarity]
	local scale = math.clamp(record.weight ^ (1 / 3), MonkeyConfig.ScaleMin, MonkeyConfig.ScaleMax)
	local model, parts = MonkeyModel.build(folder, species, {
		scale = scale,
		rarity = record.rarity,
		rarityColor = rarity.Color,
		mutation = record.mutation,
	})
	model.Name = "WildMonkey"
	local text, color = WildService.describe(record)
	parts.Label.TextColor3 = color
	MonkeyModel.setLabel(parts, text)
	MonkeyModel.setPose(parts, "Sit")
	MonkeyModel.placeAt(model, parts, point.pos + Vector3.new(0, 0.3, 0), Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)))
	return model, parts
end

local function spawnAt(biome, point, record)
	record = record or WildService.roll(biome.Id)
	local model, parts = makeModel(biome, record, point)
	local entry = {
		biome = biome,
		point = point,
		record = record,
		model = model,
		parts = parts,
		bornAt = os.clock(),
		taken = false,
		nextFidget = os.clock() + rng:NextNumber(1, 4),
	}
	point.entry = entry
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "훔치기"
	prompt.ObjectText = MonkeyConfig.Rarities[record.rarity].Name .. " 원숭이"
	prompt.HoldDuration = MonkeyConfig.PickupHoldSeconds
	prompt.MaxActivationDistance = MonkeyConfig.PickupDistance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = parts.Root
	entry.prompt = prompt
	prompt.Triggered:Connect(function(player)
		if entry.taken or not onPickup then
			return
		end
		onPickup(player, entry)
	end)
	table.insert(state[biome.Id].active, entry)

	-- 희귀 알림
	if record.rarity >= 5 then
		Remotes.notify(nil, ("✨ %s에 신화 원숭이가 나타났다!"):format(biome.Name), "warn")
	elseif record.rarity >= 4 then
		Remotes.fx("rareSpawn", point.pos, MonkeyConfig.Rarities[record.rarity].Color)
	end
	return entry
end

local function removeActive(entry)
	local list = state[entry.biome.Id].active
	local i = table.find(list, entry)
	if i then
		table.remove(list, i)
	end
	if entry.point.entry == entry then
		entry.point.entry = nil
	end
end

-- 플레이어가 집어 들었다: 목록에서 빼고 생성 지점 쿨다운 시작
function WildService.take(entry)
	entry.taken = true
	if entry.prompt then
		entry.prompt:Destroy()
		entry.prompt = nil
	end
	removeActive(entry)
	local b = entry.biome
	entry.point.readyAt = os.clock() + b.RespawnSeconds + rng:NextNumber(-b.RespawnJitter, b.RespawnJitter)
end

-- 운반 실패로 돌아온 원숭이: 같은 능력치로 둥지에 다시 놓는다 (모델은 새로 만든다)
function WildService.returnToNest(biome, record, fromPos: Vector3?)
	local st = state[biome.Id]
	local free = nil
	for _, p in st.points do
		if not p.entry then
			free = p
			break
		end
	end
	if not free then
		return
	end
	local entry = spawnAt(biome, free, record)
	if fromPos then
		Remotes.fx("poof", entry.point.pos, nil)
	end
end

local function activeCap(biome): number
	return biome.MaxActiveBase + math.ceil(#Players:GetPlayers() / 2)
end

local function tick()
	local now = os.clock()
	for _, biome in Biomes do
		local st = state[biome.Id]
		-- 소멸
		for i = #st.active, 1, -1 do
			local e = st.active[i]
			if not e.taken and now - e.bornAt > biome.DespawnSeconds then
				removeActive(e)
				e.model:Destroy()
				e.point.readyAt = now + 2
			end
		end
		-- 생성
		if #st.active < activeCap(biome) then
			local candidates = {}
			for _, p in st.points do
				if not p.entry and now >= (p.readyAt or 0) then
					table.insert(candidates, p)
				end
			end
			if #candidates > 0 then
				spawnAt(biome, candidates[rng:NextInteger(1, #candidates)], nil)
			end
		end
		-- 가만히 있는 원숭이의 작은 움직임
		for _, e in st.active do
			if now >= e.nextFidget then
				e.nextFidget = now + rng:NextNumber(2, 5)
				local poses = { "Sit", "Scratch", "Eat", "Rest" }
				MonkeyModel.setPose(e.parts, poses[rng:NextInteger(1, #poses)])
			end
		end
	end
end

function WildService.init()
	for _, biome in Biomes do
		local nest = MapService.nestCenter(biome)
		local points = {}
		for i = 1, biome.SpawnPoints do
			local a = (i / biome.SpawnPoints) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			local r = rng:NextNumber(8, 24)
			local pos = nest + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			table.insert(points, { pos = Vector3.new(pos.X, 0.3, pos.Z), readyAt = 0, entry = nil })
		end
		state[biome.Id] = { points = points, active = {} }
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 1 then
			acc = 0
			tick()
		end
	end)
end

return WildService
