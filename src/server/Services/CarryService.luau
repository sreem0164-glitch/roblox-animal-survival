-- 야생 원숭이 운반: 집기(머리 위로 올리는 연출) → 발버둥 → 바나나로 진정 → 기지 도착(성공) / 실패
-- 운반 상태는 서버만 바꾼다. 클라이언트는 Carrying·Struggle 속성을 읽어 HUD를 그린다.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Econ = require(Shared.Config.EconomyConfig)
local MonkeyConfig = require(Shared.Config.MonkeyConfig)
local Formula = require(Shared.Formula)
local Format = require(Shared.Format)

local Build = require(script.Parent.Parent.Util.Build)
local MonkeyModel = require(script.Parent.Parent.Models.MonkeyModel)
local DataService = require(script.Parent.DataService)
local BaseService = require(script.Parent.BaseService)
local WildService = require(script.Parent.WildService)
local GuardianService = require(script.Parent.GuardianService)
local EconomyService = require(script.Parent.EconomyService)
local MovementService = require(script.Parent.MovementService)
local Remotes = require(script.Parent.Remotes)

local CarryService = {}

local carries: { [Player]: any } = {}
local bananaReadyAt: { [Player]: number } = {}

local GOLD = Color3.fromRGB(255, 214, 70)

function CarryService.get(player: Player)
	return carries[player]
end

function CarryService.carryingFrom(player: Player): string?
	local c = carries[player]
	return if c then c.record.biome else nil
end

local function setAttrs(player: Player, c)
	if c then
		player:SetAttribute("Carrying", true)
		player:SetAttribute("CarryText", (WildService.describe(c.record)))
		player:SetAttribute("CarryColor", MonkeyConfig.Rarities[c.record.rarity].Color)
		player:SetAttribute("Struggle", c.struggle)
		player:SetAttribute("Personality", MonkeyConfig.Personalities[c.record.personality].Name)
	else
		player:SetAttribute("Carrying", false)
		player:SetAttribute("CarryText", nil)
		player:SetAttribute("Struggle", 0)
		player:SetAttribute("Personality", nil)
	end
end

local function cleanRecord(record)
	return {
		biome = record.biome,
		species = record.species,
		rarity = record.rarity,
		weight = record.weight,
		mutation = record.mutation,
		personality = record.personality,
	}
end

-- 실패: 원숭이는 같은 능력치로 둥지에 돌아간다
function CarryService.fail(player: Player, reason: string)
	local c = carries[player]
	if not c then
		return
	end
	carries[player] = nil
	local pos = c.parts.Root.Position
	c.model:Destroy()
	WildService.returnToNest(c.biome, cleanRecord(c.record), pos)
	setAttrs(player, nil)
	local data = DataService.get(player)
	if data then
		data.stats.failed += 1
	end
	Remotes.fx("fail", pos, nil)
	Remotes.fxTo(player, "failScreen", pos, reason)
	Remotes.notify(player, "❌ 실패: " .. reason, "fail")
end

local function succeed(player: Player, c)
	carries[player] = nil
	local data = DataService.get(player)
	local pos = c.parts.Root.Position
	c.model:Destroy()
	setAttrs(player, nil)
	if not data then
		return
	end
	local record = cleanRecord(c.record)
	record.id = DataService.newMonkeyId(player)
	data.stats.caught += 1
	local income = Formula.monkeyIncome(record, data.facility, data.rebirths)
	BaseService.addMonkey(player, record)

	Remotes.fx("success", pos, MonkeyConfig.Rarities[record.rarity].Color)
	Remotes.fxTo(player, "successScreen", pos, (WildService.describe(record)))
	Remotes.float(pos + Vector3.new(0, 5, 0), ("🎉 도착! +%s/초"):format(Format.num(income)), GOLD, 1.6)

	EconomyService.awardXP(player, Econ.XpCarrySeconds * (c.biome.Tier + 1), "운반 성공")

	-- 튜토리얼: 첫 늪 원숭이 → 늪 기본 시설 무료
	if Econ.FreeSwampFacilityOnFirstSwampMonkey and c.biome.Tier == 1 and not data.flags.freeSwampFacility then
		data.flags.freeSwampFacility = true
		if data.facility < 1 then
			EconomyService.grantFacility(player, 1, true)
		end
	end
	if not data.flags.firstCatch then
		data.flags.firstCatch = true
		Remotes.notify(player, "첫 원숭이! 기지에서 초당 코인을 번다. 빛나는 수금 패드를 밟아 코인을 모아라", "good")
	end
	if Formula.isCapped(record, data.facility) then
		Remotes.notify(player, ("%s 시설이 없어서 이 원숭이는 낮은 수익만 낸다. 기지 시설 받침대에서 지어라"):format(c.biome.Name), "warn")
	end
	EconomyService.sync(player)
end

local function pickup(player: Player, entry)
	if carries[player] then
		Remotes.notify(player, "이미 원숭이를 들고 있다", "warn")
		return
	end
	if MovementService.isStunned(player) then
		return
	end
	local root, humanoid = Build.aliveRoot(player)
	local data = DataService.get(player)
	if not root or not humanoid or not data then
		return
	end
	if not BaseService.get(player) then
		return
	end
	if not BaseService.canAccept(player) then
		Remotes.notify(player, "기지가 가득 찼다 (보관함 포함). 더 데려올 수 없다", "warn")
		return
	end
	WildService.take(entry)
	local c = {
		entry = entry,
		record = entry.record,
		biome = entry.biome,
		model = entry.model,
		parts = entry.parts,
		struggle = 0,
		lifting = true,
		startAt = os.clock(),
		phase = 0,
		eatUntil = 0,
	}
	carries[player] = c
	setAttrs(player, c)
	Remotes.fx("pickup", c.parts.Root.Position, nil)
	MonkeyModel.setLabel(c.parts, "")
	for _, d in c.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.Massless = true
		end
	end
	GuardianService.alert(c.biome.Id, player)

	-- 집어 올리는 연출: 땅 → 머리 위로 포물선 이동 후 용접
	task.spawn(function()
		local from = c.model:GetPivot()
		local T = MonkeyConfig.PickupTweenSeconds
		local t0 = os.clock()
		MonkeyModel.setPose(c.parts, "Cheer")
		while carries[player] == c do
			local r = Build.aliveRoot(player)
			if not r then
				break
			end
			local k = math.min(1, (os.clock() - t0) / T)
			local target = r.CFrame * MonkeyModel.carryOffset(c.parts.Scale)
			local cf = from:Lerp(target, k) + Vector3.new(0, math.sin(k * math.pi) * 3, 0)
			c.model:PivotTo(cf)
			if k >= 1 then
				break
			end
			task.wait()
		end
		if carries[player] ~= c then
			return
		end
		local r = Build.aliveRoot(player)
		if not r then
			CarryService.fail(player, "쓰러졌다")
			return
		end
		c.weld = MonkeyModel.attachToCharacter(c.model, c.parts, r)
		c.lifting = false
	end)
end

function CarryService.banana(player: Player)
	local c = carries[player]
	local data = DataService.get(player)
	if not c or not data then
		Remotes.notify(player, "바나나는 원숭이를 들고 있을 때 쓴다", "warn")
		return
	end
	local now = os.clock()
	if (bananaReadyAt[player] or 0) > now then
		return
	end
	if data.bananas <= 0 then
		Remotes.notify(player, "바나나가 없다. 기지에 가면 다시 채워진다", "warn")
		return
	end
	bananaReadyAt[player] = now + Econ.BananaCooldown
	data.bananas -= 1
	player:SetAttribute("Bananas", data.bananas)
	local pers = MonkeyConfig.Personalities[c.record.personality]
	if pers.BananaResets then
		c.struggle = 0
	else
		c.struggle = math.max(0, c.struggle - MonkeyConfig.BananaCalm)
	end
	c.eatUntil = now + 1.2
	player:SetAttribute("Struggle", c.struggle)
	Remotes.fx("banana", c.parts.Root.Position, nil)
	Remotes.floatTo(player, c.parts.Root.Position + Vector3.new(0, 2, 0), if pers.BananaResets then "🍌 냠냠! 완전히 진정" else "🍌 진정!", Color3.fromRGB(255, 230, 80), 1.1)
end

local function guardianNear(c, pos: Vector3, radius: number): boolean
	local g = GuardianService.Guardians[c.biome.Id]
	return g ~= nil and g.state == "chase" and (Build.flat(pos) - g.pos).Magnitude <= radius
end

local function tick(dt: number)
	local now = os.clock()
	for player, c in carries do
		local root = Build.aliveRoot(player)
		if not root then
			CarryService.fail(player, "쓰러졌다")
			continue
		end
		if c.lifting then
			continue
		end
		if BaseService.isInside(player, root.Position) then
			succeed(player, c)
			continue
		end
		-- 발버둥
		local pers = MonkeyConfig.Personalities[c.record.personality]
		local rate = pers.StrugglePerSec
		if pers.NearGuardianMult and guardianNear(c, root.Position, pers.NearGuardianRadius) then
			rate *= pers.NearGuardianMult
		end
		if now >= c.eatUntil then
			c.struggle = math.min(1, c.struggle + rate * dt)
		end
		player:SetAttribute("Struggle", c.struggle)
		if c.struggle >= 1 then
			CarryService.fail(player, "원숭이가 발버둥쳐서 빠져나갔다 (바나나를 주면 진정한다)")
			continue
		end
		-- 흔들림: 발버둥이 클수록 크게, 빠르게
		c.phase += dt * (6 + 14 * c.struggle)
		if c.weld then
			local amp = c.struggle
			c.weld.C0 = MonkeyModel.carryOffset(c.parts.Scale)
				* CFrame.new(math.sin(c.phase) * 0.5 * amp, math.abs(math.sin(c.phase * 1.3)) * 0.4 * amp, 0)
				* CFrame.Angles(0, 0, math.sin(c.phase) * 0.6 * amp)
		end
		if now < c.eatUntil then
			MonkeyModel.setPose(c.parts, "Eat")
		elseif c.struggle > 0.25 then
			MonkeyModel.setPose(c.parts, if math.sin(c.phase * 2) > 0 then "FlailA" else "FlailB")
		else
			MonkeyModel.setPose(c.parts, "Rest")
		end
		if c.struggle > 0.6 and now >= (c.nextFx or 0) then
			c.nextFx = now + 0.8
			Remotes.fx("struggle", c.parts.Root.Position, c.struggle)
		end
	end
end

function CarryService.init()
	WildService.setPickupHandler(pickup)
	Remotes.onAction("Banana", CarryService.banana)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.05 then
			tick(acc)
			acc = 0
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if carries[player] then
			CarryService.fail(player, "퇴장")
		end
		bananaReadyAt[player] = nil
	end)
end

return CarryService
