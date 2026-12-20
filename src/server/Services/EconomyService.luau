-- 코인 수익(초당 적립 → 수금 패드), 러닝머신 훈련, 러닝머신 강화, 서식지 시설, 속도 경험치
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Econ = require(Shared.Config.EconomyConfig)
local Formula = require(Shared.Formula)
local Format = require(Shared.Format)

local Build = require(script.Parent.Parent.Util.Build)
local DataService = require(script.Parent.DataService)
local BaseService = require(script.Parent.BaseService)
local Remotes = require(script.Parent.Remotes)

local EconomyService = {}

local GOLD = Color3.fromRGB(255, 214, 70)
local SPEED_GREEN = Color3.fromRGB(120, 255, 140)

local trainAccum: { [Player]: number } = {}
local trainFloatAt: { [Player]: number } = {}
local collectDebounce: { [Player]: number } = {}

function EconomyService.sync(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	player:SetAttribute("Coins", data.coins)
	player:SetAttribute("Agility", data.agility)
	player:SetAttribute("Speed", Formula.speed(data.agility))
	player:SetAttribute("TrainLevel", data.trainLevel)
	player:SetAttribute("TrainCap", Formula.trainLevelCap(data.facility, data.rebirths))
	player:SetAttribute("TrainCost", Formula.trainCost(data.trainLevel))
	player:SetAttribute("TrainGain", Formula.trainGain(data.trainLevel, data.rebirths))
	player:SetAttribute("Facility", data.facility)
	player:SetAttribute("Bananas", data.bananas)
	player:SetAttribute("BananaMax", Econ.BananaMax)
	player:SetAttribute("Rebirths", data.rebirths)
	local base = BaseService.get(player)
	if base and base.console then
		local prompt = base.console:FindFirstChildOfClass("ProximityPrompt")
		local cap = Formula.trainLevelCap(data.facility, data.rebirths)
		if prompt then
			if data.trainLevel >= cap then
				prompt.ObjectText = ("Lv.%d (상한: 다음 서식지 시설 필요)"):format(data.trainLevel)
			else
				prompt.ObjectText = ("Lv.%d → %d · %s 코인"):format(data.trainLevel, data.trainLevel + 1, Format.num(Formula.trainCost(data.trainLevel)))
			end
		end
		if base.treadmillLabel then
			base.treadmillLabel.Text = ("🏃 러닝머신 Lv.%d\n초당 민첩 +%s"):format(data.trainLevel, Format.num(Formula.trainGain(data.trainLevel, data.rebirths)))
		end
	end
end

-- 러닝머신 외 속도 경험치. seconds = "러닝머신 n초분"
function EconomyService.awardXP(player: Player, seconds: number, reason: string)
	local data = DataService.get(player)
	if not data or seconds <= 0 then
		return
	end
	local gain = Formula.trainGain(data.trainLevel, data.rebirths) * seconds
	local before = Formula.speed(data.agility)
	data.agility += gain
	local root = Build.aliveRoot(player)
	if root then
		Remotes.floatTo(player, root.Position + Vector3.new(0, 4, 0), ("+민첩 %s (%s)"):format(Format.num(gain), reason), SPEED_GREEN, 1)
	end
	EconomyService.sync(player)
	EconomyService.speedFeedback(player, before)
end

function EconomyService.speedFeedback(player: Player, beforeSpeed: number)
	local data = DataService.get(player)
	local after = Formula.speed(data.agility)
	if math.floor(after) > math.floor(beforeSpeed) then
		local root = Build.aliveRoot(player)
		if root then
			Remotes.floatTo(player, root.Position + Vector3.new(0, 6, 0), ("⚡ 야생 속도 %d → %d"):format(math.floor(beforeSpeed), math.floor(after)), SPEED_GREEN, 1.4)
		end
	end
end

function EconomyService.grantFacility(player: Player, tier: number, free: boolean)
	local data = DataService.get(player)
	if not data or data.facility >= tier then
		return
	end
	data.facility = tier
	BaseService.refreshFacilityPads(player)
	BaseService.arrange(player)
	EconomyService.sync(player)
	local base = BaseService.get(player)
	local biome = Formula.BiomeByTier[tier]
	local pad = base and base.facilityPads[tier]
	if pad then
		Remotes.fx("facility", pad.part.Position, nil)
	end
	if free then
		Remotes.notify(player, ("🎁 튜토리얼 보상: %s 시설 무료 해금! 이제 %s 원숭이가 제값을 번다"):format(biome.Name, biome.Name), "good")
	else
		Remotes.notify(player, ("🏗 %s 시설 완성! %s 원숭이 수익 정상화"):format(biome.Name, biome.Name), "good")
	end
end

local function buyFacility(player: Player, tier: number)
	local data = DataService.get(player)
	if not data then
		return
	end
	if tier ~= data.facility + 1 then
		Remotes.notify(player, "시설은 순서대로 지어야 한다", "warn")
		return
	end
	local biome = Formula.BiomeByTier[tier]
	local has = false
	for _, m in data.monkeys do
		local b = Formula.BiomeById[m.biome]
		if b and b.Tier >= tier then
			has = true
			break
		end
	end
	if not has then
		Remotes.notify(player, ("%s 원숭이를 먼저 데려와야 지을 수 있다"):format(biome.Name), "warn")
		return
	end
	local cost = Formula.facilityCost(tier, data.rebirths)
	if data.coins < cost then
		Remotes.notify(player, ("코인이 부족하다 (%s / %s)"):format(Format.num(data.coins), Format.num(cost)), "warn")
		return
	end
	data.coins -= cost
	EconomyService.grantFacility(player, tier, false)
end

local function buyTraining(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local cap = Formula.trainLevelCap(data.facility, data.rebirths)
	if data.trainLevel >= cap then
		Remotes.notify(player, "러닝머신 상한이다. 다음 서식지 시설을 지으면 상한이 오른다", "warn")
		return
	end
	local cost = Formula.trainCost(data.trainLevel)
	if data.coins < cost then
		Remotes.notify(player, ("코인이 부족하다 (%s / %s)"):format(Format.num(data.coins), Format.num(cost)), "warn")
		return
	end
	data.coins -= cost
	data.trainLevel += 1
	EconomyService.sync(player)
	local base = BaseService.get(player)
	if base then
		Remotes.fx("upgrade", base.console.Position, nil)
	end
	Remotes.notify(player, ("러닝머신 Lv.%d! 초당 민첩 +%s"):format(data.trainLevel, Format.num(Formula.trainGain(data.trainLevel, data.rebirths))), "good")
end

function EconomyService.collect(player: Player)
	local base = BaseService.get(player)
	local data = DataService.get(player)
	if not base or not data then
		return
	end
	local amount = math.floor(base.bank)
	if amount < 1 then
		return
	end
	base.bank -= amount
	data.coins += amount
	Remotes.float(base.collectPad.Position + Vector3.new(0, 4, 0), "+" .. Format.num(amount) .. " 코인", GOLD, 1.6)
	Remotes.fx("collect", base.collectPad.Position, nil)
	EconomyService.sync(player)
end

-- 기지가 만들어진 뒤 프롬프트/패드 연결
function EconomyService.hookBase(player: Player)
	local base = BaseService.get(player)
	if not base then
		return
	end
	local prompt = Build.prompt(base.console, "러닝머신 강화", "", 0.3, 10)
	prompt.Triggered:Connect(function(who)
		if who == player then
			buyTraining(player)
		else
			Remotes.notify(who, "다른 사람의 기지다", "warn")
		end
	end)
	for tier, pad in base.facilityPads do
		if pad.prompt then
			pad.prompt.Triggered:Connect(function(who)
				if who == player then
					buyFacility(player, tier)
				end
			end)
		end
	end
	base.collectPad.Touched:Connect(function(hit)
		local char = player.Character
		if not char or not hit:IsDescendantOf(char) then
			return
		end
		local now = os.clock()
		if (collectDebounce[player] or 0) > now then
			return
		end
		collectDebounce[player] = now + 0.5
		EconomyService.collect(player)
	end)
	EconomyService.sync(player)
end

local function incomeTick(dt: number)
	for _, player in Players:GetPlayers() do
		local base = BaseService.get(player)
		local data = DataService.get(player)
		if base and data then
			local income = player:GetAttribute("IncomePerSec") or 0
			base.bank += income * dt
			base.collectLabel.Text = ("💰 %s\n밟아서 수금 (+%s/초)"):format(Format.num(base.bank), Format.num(income))
			player:SetAttribute("Bank", base.bank)
			data.playSeconds += dt
		end
	end
end

local function trainTick(dt: number)
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		local root = Build.aliveRoot(player)
		local onBelt = data ~= nil and root ~= nil and BaseService.isOnTreadmill(player, root.Position)
		player:SetAttribute("Training", onBelt)
		if onBelt then
			local before = Formula.speed(data.agility)
			local gain = Formula.trainGain(data.trainLevel, data.rebirths) * dt
			data.agility += gain
			trainAccum[player] = (trainAccum[player] or 0) + gain
			if now >= (trainFloatAt[player] or 0) then
				trainFloatAt[player] = now + 1
				Remotes.floatTo(player, root.Position + Vector3.new(0, 4, 0), "+민첩 " .. Format.num(trainAccum[player]), SPEED_GREEN, 0.9)
				trainAccum[player] = 0
			end
			player:SetAttribute("Agility", data.agility)
			player:SetAttribute("Speed", Formula.speed(data.agility))
			EconomyService.speedFeedback(player, before)
		end
	end
end

function EconomyService.init()
	local incomeAcc, trainAcc = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		incomeAcc += dt
		trainAcc += dt
		if incomeAcc >= Econ.IncomeTickSeconds then
			incomeTick(incomeAcc)
			incomeAcc = 0
		end
		if trainAcc >= Econ.TrainTickSeconds then
			trainTick(trainAcc)
			trainAcc = 0
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		trainAccum[p] = nil
		trainFloatAt[p] = nil
		collectDebounce[p] = nil
	end)
end

return EconomyService
