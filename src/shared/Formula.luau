-- 서버와 클라이언트가 같이 쓰는 공식. 수치는 Config에서 온다.
local Config = script.Parent.Config
local Econ = require(Config.EconomyConfig)
local Biomes = require(Config.BiomeConfig)
local MonkeyConfig = require(Config.MonkeyConfig)

local Formula = {}

local biomeById = {}
local biomeByTier = {}
for _, b in Biomes do
	biomeById[b.Id] = b
	biomeByTier[b.Tier] = b
end
Formula.BiomeById = biomeById
Formula.BiomeByTier = biomeByTier

function Formula.speed(agility: number): number
	return math.min(Econ.SpeedMax, Econ.SpeedBase + Econ.SpeedPerLog * math.log10(1 + math.max(0, agility)))
end

function Formula.guardianSpeed(biome): number
	return math.max(biome.Guardian.MinSpeed, Econ.GuardianSpeedFactor * Formula.speed(biome.AgilityReq))
end

function Formula.rebirthMult(rebirths: number): number
	return 1 + Econ.RebirthIncome * rebirths
end

function Formula.trainGain(level: number, rebirths: number): number
	return Econ.TrainGain0 * Econ.TrainGrowth ^ level * (1 + Econ.RebirthTrain * rebirths)
end

function Formula.trainCost(level: number): number
	return math.floor(Econ.TrainCost0 * Econ.TrainCostGrowth ^ level + 0.5)
end

function Formula.trainLevelCap(facilityTier: number, rebirths: number): number
	return Econ.TrainLevelPerTier * (facilityTier + 1) + math.floor(Econ.TrainLevelPerRebirth * rebirths)
end

function Formula.facilityCost(tier: number, rebirths: number): number
	local b = biomeByTier[tier]
	if not b then
		return math.huge
	end
	return math.floor(Econ.FacilityK * b.BaseIncome * Formula.rebirthMult(rebirths) ^ Econ.FacilityExp + 0.5)
end

-- 원숭이 1마리의 초당 수익 (구역 배율 제외)
function Formula.monkeyIncome(record, facilityTier: number, rebirths: number): number
	local biome = biomeById[record.biome]
	if not biome then
		return 0
	end
	local tier = biome.Tier
	if Econ.FacilityMode == "cap" and tier > facilityTier then
		tier = facilityTier
	end
	local base = biomeByTier[tier].BaseIncome
	local rarity = MonkeyConfig.Rarities[record.rarity]
	local mutation = MonkeyConfig.Mutations[record.mutation or 0]
	return base
		* (rarity and rarity.Mult or 1)
		* (record.weight or 1)
		* (mutation and mutation.Mult or 1)
		* Formula.rebirthMult(rebirths)
end

-- 원숭이 화면 크기 = clamp(크기^(1/3)) × 등급 배율
function Formula.monkeyScale(record): number
	local rarity = MonkeyConfig.Rarities[record.rarity]
	local s = math.clamp((record.weight or 1) ^ (1 / 3), MonkeyConfig.ScaleMin, MonkeyConfig.ScaleMax)
	return s * (rarity and rarity.SizeMult or 1)
end

-- 시설이 없어서 상한이 걸렸는가
function Formula.isCapped(record, facilityTier: number): boolean
	local biome = biomeById[record.biome]
	return biome ~= nil and Econ.FacilityMode == "cap" and biome.Tier > facilityTier
end

return Formula
