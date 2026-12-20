-- 시험용 원숭이: 서버 공통 생성 + 먼저 들어 올린 사람만 획득(중복 획득 방지), 머리 위 운반,
-- 발버둥/바나나, 낙하 착지 판정, 기지 도착 성공, 실패 시 둥지로 복귀
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").WTShared
local Config = require(Shared.WTConfig)
local Geometry = require(Shared.Geometry)
local MonkeyConfig = require(Shared.MonkeyConfig)

local Build = require(script.Parent.Util.Build)
local MonkeyModel = require(script.Parent.Models.MonkeyModel)
local Remotes = require(script.Parent.Remotes)

local Monkeys = {}

local M = Config.Monkey
local F = Config.Fall
local rng = Random.new()

local folder = Instance.new("Folder")
folder.Name = "TestMonkeys"
folder.Parent = Workspace

local points: { [number]: { any } } = {} -- floorId → { {pos, entry, readyAt} }
local carries: { [Player]: any } = {}
local bananaAt: { [Player]: number } = {}

-- Main에서 연결
local hooks = {
	baseCenter = function(_p: Player): Vector3?
		return nil
	end,
	onPickup = function(_p: Player, _floor: number) end,
	onCarryEnd = function(_p: Player) end,
}
function Monkeys.setHooks(h)
	for k, v in h do
		hooks[k] = v
	end
end

local function roll(floorId: number)
	local x, acc, rarity = rng:NextNumber(), 0, 1
	for i, r in MonkeyConfig.Rarities do
		acc += r.Chance
		if x < acc then
			rarity = i
			break
		end
	end
	local species = MonkeyConfig.Species.Forest
	return {
		floor = floorId,
		species = rng:NextInteger(1, #species),
		rarity = rarity,
		weight = math.clamp(math.exp(rng:NextNumber(-1, 1)), MonkeyConfig.WeightMin, 4),
		mutation = 0,
	}
end

local function scaleOf(record): number
	local r = MonkeyConfig.Rarities[record.rarity]
	return math.clamp(record.weight ^ (1 / 3), MonkeyConfig.ScaleMin, MonkeyConfig.ScaleMax) * (r.SizeMult or 1)
end

local function isTutorial(player: Player): boolean
	return (player:GetAttribute("Successes") or 0) == 0
end

local pickup -- forward

local function spawnAt(point, record)
	record = record or roll(point.floor)
	local species = MonkeyConfig.Species.Forest[record.species]
	local rarity = MonkeyConfig.Rarities[record.rarity]
	local model, parts = MonkeyModel.build(folder, species, { scale = scaleOf(record), rarity = record.rarity, rarityColor = rarity.Color })
	model.Name = "WildMonkey"
	parts.Label.TextColor3 = rarity.Color
	MonkeyModel.setLabel(parts, ("%s 원숭이 · %s"):format(rarity.Name, Config.Floors[point.floor].Name))
	MonkeyModel.setPose(parts, "Sit")
	MonkeyModel.placeAt(model, parts, point.pos + Vector3.new(0, 0.2, 0), -Geometry.polar(Geometry.angleOf(point.pos), 1, 0))
	local entry = { point = point, record = record, model = model, parts = parts, taken = false }
	point.entry = entry
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "데려오기"
	prompt.ObjectText = rarity.Name .. " 원숭이"
	prompt.HoldDuration = M.PickupHold
	prompt.MaxActivationDistance = M.PickupDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = parts.Root
	entry.prompt = prompt
	prompt.Triggered:Connect(function(player)
		pickup(player, entry)
	end)
	return entry
end

local function freePoint(floorId: number)
	local list = {}
	for _, p in points[floorId] do
		if not p.entry then
			table.insert(list, p)
		end
	end
	return if #list > 0 then list[rng:NextInteger(1, #list)] else nil
end

local function setAttrs(player: Player, c)
	player:SetAttribute("Carrying", c ~= nil)
	player:SetAttribute("CarryFloor", c and c.floor or 0)
	player:SetAttribute("Struggle", c and c.struggle or 0)
	player:SetAttribute("NetSaves", c and c.netSaves or 0)
	player:SetAttribute("CarryModel", c and c.model.Name or nil)
end

local function moodText(struggle: number): string
	if struggle >= 0.8 then
		return "😱"
	elseif struggle >= 0.5 then
		return "😟"
	end
	return "😊"
end

function Monkeys.isCarrying(player: Player): boolean
	return carries[player] ~= nil
end

function Monkeys.carryFloor(player: Player): number?
	local c = carries[player]
	return c and c.floor
end

function Monkeys.addStruggle(player: Player, amount: number, reason: string)
	local c = carries[player]
	if not c then
		return
	end
	c.struggle = math.min(1, c.struggle + amount)
	player:SetAttribute("Struggle", c.struggle)
	Remotes.fx("struggle", c.parts.Root.Position, c.struggle)
	Remotes.notify(player, ("😟 %s (발버둥 +%d%%)"):format(reason, math.floor(amount * 100)), "warn")
end

function Monkeys.fail(player: Player, reason: string)
	local c = carries[player]
	if not c then
		return
	end
	carries[player] = nil
	local pos = c.parts.Root.Position
	c.model:Destroy()
	setAttrs(player, nil)
	local p = freePoint(c.floor)
	if p then
		spawnAt(p, c.record)
		Remotes.fx("poof", p.pos, nil)
	end
	Remotes.fx("fail", pos, nil)
	Remotes.fxTo(player, "failScreen", pos, reason)
	Remotes.notify(player, "❌ 실패: " .. reason, "fail")
	hooks.onCarryEnd(player)
end

local function succeed(player: Player, c)
	carries[player] = nil
	local pos = c.parts.Root.Position
	c.model:Destroy()
	setAttrs(player, nil)
	local n = (player:GetAttribute("Successes") or 0) + 1
	player:SetAttribute("Successes", n)
	player:SetAttribute("Tutorial", false)
	Remotes.fx("success", pos, MonkeyConfig.Rarities[c.record.rarity].Color)
	Remotes.fxTo(player, "successScreen", pos, ("%s 성공! (누적 %d회, 걸린 시간 %.1f초)"):format(Config.Floors[c.floor].Name, n, os.clock() - c.startAt))
	if c.floor == 2 and not player:GetAttribute("Floor2Reward") then
		player:SetAttribute("Floor2Reward", true)
		Remotes.notify(player, "🎁 튜토리얼 보상: 2층 시설 무료 해금 (시험 단계: 알림만)", "good")
	end
	hooks.onCarryEnd(player)
end

-- 착지 판정: ClimbServer가 호출 (drop = 떨어진 높이)
function Monkeys.onLand(player: Player, drop: number, onNet: boolean)
	local c = carries[player]
	if not c then
		return
	end
	local mult = if c.tutorial then F.Tutorial.DropMult else 1
	local struggleDrop = F.StruggleDrop * mult
	local escapeDrop = F.EscapeDrop * mult
	if drop < struggleDrop then
		return
	end
	if onNet and c.netSaves > 0 then
		c.netSaves -= 1
		player:SetAttribute("NetSaves", c.netSaves)
		Remotes.fx("net", c.parts.Root.Position, nil)
		Monkeys.addStruggle(player, F.NetStruggleAdd, ("잎 그물이 받아 줬다! 구조 %d번 남음"):format(c.netSaves))
		return
	end
	if drop >= escapeDrop then
		Monkeys.fail(player, ("원숭이가 나뭇가지를 잡고 도망쳤다 (%.0f스터드 낙하). 덩굴·미끄럼틀로 내려가자"):format(drop))
	else
		Monkeys.addStruggle(player, F.StruggleAdd, ("높은 곳에서 떨어져 깜짝 놀랐다 (%.0f스터드)"):format(drop))
	end
end

pickup = function(player: Player, entry)
	if entry.taken or carries[player] then
		return
	end
	local root = Build.aliveRoot(player)
	if not root then
		return
	end
	-- 서버 단일 스레드에서 즉시 표시 → 같은 원숭이를 두 명이 얻을 수 없다
	entry.taken = true
	if entry.prompt then
		entry.prompt:Destroy()
	end
	entry.point.entry = nil
	entry.point.readyAt = os.clock() + M.RespawnSeconds
	local tutorial = isTutorial(player)
	local c = {
		record = entry.record,
		floor = entry.point.floor,
		model = entry.model,
		parts = entry.parts,
		struggle = 0,
		netSaves = 1 + (if tutorial then F.Tutorial.ExtraNetSaves else 0),
		tutorial = tutorial,
		lifting = true,
		phase = 0,
		eatUntil = 0,
		startAt = os.clock(),
	}
	c.model.Name = "Carry_" .. player.UserId
	carries[player] = c
	setAttrs(player, c)
	MonkeyModel.setLabel(c.parts, "😊")
	for _, d in c.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.Massless = true
		end
	end
	Remotes.fx("pickup", c.parts.Root.Position, nil)
	hooks.onPickup(player, c.floor)

	task.spawn(function()
		local from = c.model:GetPivot()
		local t0 = os.clock()
		MonkeyModel.setPose(c.parts, "Cheer")
		while carries[player] == c do
			local r = Build.aliveRoot(player)
			if not r then
				break
			end
			local k = math.min(1, (os.clock() - t0) / 0.35)
			c.model:PivotTo(from:Lerp(r.CFrame * MonkeyModel.carryOffset(c.parts.Scale), k) + Vector3.new(0, math.sin(k * math.pi) * 3, 0))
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
			Monkeys.fail(player, "쓰러졌다")
			return
		end
		c.weld = MonkeyModel.attachToCharacter(c.model, c.parts, r)
		c.lifting = false
	end)
end

local function banana(player: Player)
	local c = carries[player]
	if not c then
		return
	end
	local now = os.clock()
	if (bananaAt[player] or 0) > now then
		return
	end
	bananaAt[player] = now + M.BananaCooldown
	c.struggle = math.max(0, c.struggle - M.BananaCalm)
	c.eatUntil = now + 1.2
	player:SetAttribute("Struggle", c.struggle)
	Remotes.fx("banana", c.parts.Root.Position, nil)
end

local function tick(dt: number)
	local now = os.clock()
	for player, c in carries do
		local root = Build.aliveRoot(player)
		if not root then
			Monkeys.fail(player, "쓰러졌다")
			continue
		end
		if c.lifting then
			continue
		end
		local base = hooks.baseCenter(player)
		if base and root.Position.Y < Config.GroundMaxY and (Build.flat(root.Position) - Build.flat(base)).Magnitude <= Config.DepositRadius then
			succeed(player, c)
			continue
		end
		if now >= c.eatUntil then
			c.struggle = math.min(1, c.struggle + M.StrugglePerSec * dt)
		end
		player:SetAttribute("Struggle", c.struggle)
		if c.struggle >= 1 then
			Monkeys.fail(player, "원숭이가 발버둥쳐서 빠져나갔다 (🍌 바나나로 진정시키자)")
			continue
		end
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
		MonkeyModel.setLabel(c.parts, moodText(c.struggle))
	end
	-- 재생성
	for _, list in points do
		for _, p in list do
			if not p.entry and now >= (p.readyAt or 0) then
				spawnAt(p, nil)
			end
		end
	end
end

function Monkeys.init()
	for floorId, list in Geometry.MonkeySpawns do
		points[floorId] = {}
		for _, pos in list do
			table.insert(points[floorId], { pos = pos, floor = floorId, entry = nil, readyAt = 0 })
		end
	end
	Remotes.onAction("Banana", banana, 0.2)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.05 then
			tick(acc)
			acc = 0
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		if carries[p] then
			Monkeys.fail(p, "퇴장")
		end
		bananaAt[p] = nil
	end)
end

return Monkeys
