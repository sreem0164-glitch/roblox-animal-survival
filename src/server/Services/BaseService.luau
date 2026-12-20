-- 개인 기지: 소켓 배정, 기지 생성, 원숭이 배치(보호 구역/놀이터/보관함), 기지 안 자유 이동
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local BaseConfig = require(Shared.Config.BaseConfig)
local Econ = require(Shared.Config.EconomyConfig)
local MonkeyConfig = require(Shared.Config.MonkeyConfig)
local Formula = require(Shared.Formula)
local Format = require(Shared.Format)

local Build = require(script.Parent.Parent.Util.Build)
local MonkeyModel = require(script.Parent.Parent.Models.MonkeyModel)
local DataService = require(script.Parent.DataService)

local BaseService = {}

local basesFolder = Instance.new("Folder")
basesFolder.Name = "Bases"
basesFolder.Parent = Workspace

local bases: { [Player]: any } = {}
local usedSockets: { [number]: Player } = {}
local rng = Random.new()

BaseService.Bases = bases

local function socketCFrame(index: number): CFrame
	local a = (index - 1) / GameConfig.BaseSockets * math.pi * 2
	local pos = Vector3.new(math.sin(a), 0, math.cos(a)) * GameConfig.RingRadius
	-- +Z(로컬) = 광장 쪽 입구. LookVector(-Z)는 바깥을 본다.
	return CFrame.lookAt(pos, pos * 2)
end

local function localPos(base, x: number, z: number, y: number?): Vector3
	return (base.cf * CFrame.new(x, y or 0, z)).Position
end

local function rectPoint(zone, margin: number): (number, number)
	return rng:NextNumber(zone.X - zone.W / 2 + margin, zone.X + zone.W / 2 - margin),
		rng:NextNumber(zone.Z - zone.D / 2 + margin, zone.Z + zone.D / 2 - margin)
end

local function fence(parent: Instance, cf: CFrame, length: number, color: Color3, transparency: number?)
	Build.part({
		Name = "Fence",
		Size = Vector3.new(length, BaseConfig.FenceHeight, 0.6),
		CFrame = cf * CFrame.new(0, BaseConfig.FenceHeight / 2 + 0.3, 0),
		Color = color,
		Material = Enum.Material.WoodPlanks,
		Transparency = transparency or 0,
		Parent = parent,
	})
end

local function buildFacilityVisual(base, tier: number)
	local pad = base.facilityPads[tier]
	if not pad then
		return
	end
	if pad.built then
		return
	end
	pad.built = true
	local cf = base.cf * CFrame.new(pad.cfg.X, 0, pad.cfg.Z)
	pad.part.Color = Color3.fromRGB(120, 200, 120)
	if tier == 0 then
		Build.part({ Name = "Facility", Size = Vector3.new(1.2, 7, 1.2), CFrame = cf * CFrame.new(0, 3.8, 0), Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood, Parent = base.folder })
		Build.part({ Name = "Facility", Shape = Enum.PartType.Ball, Size = Vector3.one * 6, CFrame = cf * CFrame.new(0, 8, 0), Color = Color3.fromRGB(80, 160, 60), Material = Enum.Material.Grass, CanCollide = false, Parent = base.folder })
		Build.part({ Name = "Facility", Size = Vector3.new(5, 0.4, 0.4), CFrame = cf * CFrame.new(0, 5, 0), Color = Color3.fromRGB(150, 110, 60), Parent = base.folder })
	else
		for _, x in { -2, 2 } do
			Build.part({ Name = "Facility", Size = Vector3.new(0.6, 5, 0.6), CFrame = cf * CFrame.new(x, 2.8, 0), Color = Color3.fromRGB(95, 75, 55), Material = Enum.Material.Wood, Parent = base.folder })
		end
		Build.part({ Name = "Facility", Size = Vector3.new(6, 0.5, 4), CFrame = cf * CFrame.new(0, 5.3, 0), Color = Color3.fromRGB(60, 100, 50), Material = Enum.Material.Grass, Parent = base.folder })
		local water = Build.part({ Name = "Facility", Size = Vector3.new(5, 0.3, 3), CFrame = cf * CFrame.new(0, 0.6, 0), Color = Color3.fromRGB(60, 120, 170), Material = Enum.Material.Glass, CanCollide = false, Parent = base.folder })
		water.Transparency = 0.3
	end
	if pad.prompt then
		pad.prompt:Destroy()
		pad.prompt = nil
	end
	pad.label.Text = pad.cfg.Name .. "\n<font color='#8CFF8C'>완성</font>"
end

function BaseService.refreshFacilityPads(player: Player)
	local base = bases[player]
	local data = DataService.get(player)
	if not base or not data then
		return
	end
	for tier, pad in base.facilityPads do
		if tier <= data.facility then
			buildFacilityVisual(base, tier)
		elseif pad.label then
			local cost = Formula.facilityCost(tier, data.rebirths)
			local biome = Formula.BiomeByTier[tier]
			pad.label.Text = ("%s\n<font color='#FFD24A'>%s 코인</font>\n%s 원숭이 필요"):format(pad.cfg.Name, Format.num(cost), biome and biome.Name or "?")
			if pad.prompt then
				pad.prompt.ObjectText = ("%s 코인"):format(Format.num(cost))
			end
		end
	end
end

local function buildBase(player: Player, socket: number)
	local cf = socketCFrame(socket)
	local folder = Instance.new("Folder")
	folder.Name = "Base_" .. player.UserId
	folder:SetAttribute("OwnerId", player.UserId)
	folder.Parent = basesFolder

	local monkeys = Instance.new("Folder")
	monkeys.Name = "Monkeys"
	monkeys.Parent = folder

	local S = BaseConfig.Size
	local base = {
		player = player,
		socket = socket,
		cf = cf,
		folder = folder,
		monkeysFolder = monkeys,
		entries = {},
		bank = 0,
		facilityPads = {},
	}

	Build.part({ Name = "Floor", Size = Vector3.new(S, 0.5, S), CFrame = cf * CFrame.new(0, 0.25, 0), Color = Color3.fromRGB(150, 120, 85), Material = Enum.Material.WoodPlanks, Parent = folder })
	local pz = BaseConfig.PlayZone
	Build.part({ Name = "PlayZone", Size = Vector3.new(pz.W, 0.1, pz.D), CFrame = cf * CFrame.new(pz.X, 0.55, pz.Z), Color = Color3.fromRGB(225, 205, 150), Material = Enum.Material.Sand, CanCollide = false, Parent = folder })
	local pr = BaseConfig.ProtectZone
	Build.part({ Name = "ProtectZone", Size = Vector3.new(pr.W, 0.1, pr.D), CFrame = cf * CFrame.new(pr.X, 0.55, pr.Z), Color = Color3.fromRGB(150, 210, 170), Material = Enum.Material.Grass, CanCollide = false, Parent = folder })

	-- 바깥 울타리 (입구 쪽 +Z는 가운데를 비운다)
	local wood = Color3.fromRGB(120, 85, 50)
	fence(folder, cf * CFrame.new(0, 0, -S / 2), S, wood)
	fence(folder, cf * CFrame.new(-S / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), S, wood)
	fence(folder, cf * CFrame.new(S / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), S, wood)
	fence(folder, cf * CFrame.new(-S / 2 + 12, 0, S / 2), 24, wood)
	fence(folder, cf * CFrame.new(S / 2 - 12, 0, S / 2), 24, wood)
	-- 보호 구역 울타리 (반투명 초록)
	local green = Color3.fromRGB(90, 200, 130)
	fence(folder, cf * CFrame.new(pr.X, 0, pr.Z + pr.D / 2), pr.W, green, 0.4)
	Build.sign(cf * CFrame.new(pr.X + pr.W / 2 + 3, 0, pr.Z) * CFrame.Angles(0, math.rad(180), 0), ("보호 구역\n수익 %d%% · 약탈 불가"):format(Econ.ProtectRate * 100), folder, 10)

	Build.sign(cf * CFrame.new(-20, 0, S / 2 + 3) * CFrame.Angles(0, math.rad(180), 0), player.DisplayName .. "의 기지", folder, 18)

	-- 수금 패드
	local cp = BaseConfig.CollectPad
	local pad = Build.part({ Name = "CollectPad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 8, 8), CFrame = cf * CFrame.new(cp.X, 0.6, cp.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 205, 60), Material = Enum.Material.Neon, CanCollide = false, CanTouch = true, Parent = folder })
	base.collectPad = pad
	base.collectLabel = Build.label(pad, 3.5, 220, 60, 120)
	base.collectLabel.Text = "💰 0\n밟아서 수금"

	-- 러닝머신
	local tm = BaseConfig.Treadmill
	Build.part({ Name = "TreadmillFrame", Size = Vector3.new(tm.W + 1, 0.6, tm.D + 1), CFrame = cf * CFrame.new(tm.X, 0.5, tm.Z), Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal, Parent = folder })
	local belt = Build.part({ Name = "TreadmillBelt", Size = Vector3.new(tm.W, 0.3, tm.D), CFrame = cf * CFrame.new(tm.X, 0.9, tm.Z), Color = Color3.fromRGB(30, 30, 35), Material = Enum.Material.Rubber, Parent = folder })
	for i = 0, 5 do
		Build.part({ Name = "TreadmillStripe", Size = Vector3.new(tm.W - 0.4, 0.05, 0.4), CFrame = cf * CFrame.new(tm.X, 1.07, tm.Z - tm.D / 2 + 1 + i * (tm.D / 6)), Color = Color3.fromRGB(255, 200, 60), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, Parent = belt })
	end
	base.treadmillLabel = Build.label(belt, 4, 200, 50, 80)
	base.treadmillLabel.Text = "🏃 러닝머신\n위에 서 있으면 민첩 상승"
	local console = Build.part({ Name = "TreadmillConsole", Size = Vector3.new(3, 3.5, 1), CFrame = cf * CFrame.new(BaseConfig.TreadmillConsole.X, 2, BaseConfig.TreadmillConsole.Z), Color = Color3.fromRGB(80, 80, 90), Material = Enum.Material.Metal, Parent = folder })
	base.console = console

	-- 바나나 나무 (들어오면 바나나 충전)
	local bt = BaseConfig.BananaTree
	Build.part({ Name = "BananaTrunk", Size = Vector3.new(1.4, 9, 1.4), CFrame = cf * CFrame.new(bt.X, 4.8, bt.Z), Color = Color3.fromRGB(120, 95, 50), Material = Enum.Material.Wood, Parent = folder })
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2
		Build.part({ Name = "BananaLeaf", Size = Vector3.new(6, 0.3, 2), CFrame = cf * CFrame.new(bt.X, 9.4, bt.Z) * CFrame.Angles(0, a, math.rad(-20)) * CFrame.new(3, 0, 0), Color = Color3.fromRGB(70, 160, 60), Material = Enum.Material.Grass, CanCollide = false, Parent = folder })
	end
	local bunch = Build.part({ Name = "Bananas", Size = Vector3.new(1.6, 1.6, 1.6), CFrame = cf * CFrame.new(bt.X + 0.9, 8, bt.Z), Color = Color3.fromRGB(255, 220, 60), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = folder })
	Build.label(bunch, 2.5, 160, 36, 60).Text = "🍌 바나나 충전소"

	-- 서식지 시설 받침대
	for _, fp in BaseConfig.FacilityPads do
		local part = Build.part({ Name = "FacilityPad" .. fp.Tier, Size = Vector3.new(7, 0.4, 7), CFrame = cf * CFrame.new(fp.X, 0.7, fp.Z), Color = Color3.fromRGB(140, 140, 140), Material = Enum.Material.Concrete, Parent = folder })
		local label = Build.label(part, 4.5, 200, 70, 80)
		local entry = { cfg = fp, part = part, label = label, built = false, prompt = nil :: ProximityPrompt? }
		if fp.Tier > 0 then
			entry.prompt = Build.prompt(part, "시설 짓기", "", 0.5, 10)
		end
		base.facilityPads[fp.Tier] = entry
	end

	bases[player] = base
	return base
end

function BaseService.assign(player: Player)
	for _, idx in BaseConfig.SocketOrder do
		if idx <= GameConfig.BaseSockets and not usedSockets[idx] then
			usedSockets[idx] = player
			local base = buildBase(player, idx)
			BaseService.refreshFacilityPads(player)
			BaseService.arrange(player)
			return base
		end
	end
	warn("[BaseService] 빈 기지 소켓이 없다")
	return nil
end

function BaseService.get(player: Player)
	return bases[player]
end

function BaseService.remove(player: Player)
	local base = bases[player]
	if not base then
		return
	end
	usedSockets[base.socket] = nil
	base.folder:Destroy()
	bases[player] = nil
end

function BaseService.center(player: Player): Vector3?
	local base = bases[player]
	return base and base.cf.Position
end

function BaseService.recallCFrame(player: Player): CFrame?
	local base = bases[player]
	if not base then
		return nil
	end
	local rp = BaseConfig.RecallPoint
	local p = localPos(base, rp.X, rp.Z, 3)
	return CFrame.lookAt(p, base.cf.Position + Vector3.new(0, 3, 0))
end

function BaseService.isInside(player: Player, pos: Vector3, radius: number?): boolean
	local base = bases[player]
	if not base then
		return false
	end
	return (Build.flat(pos) - Build.flat(base.cf.Position)).Magnitude <= (radius or BaseConfig.DepositRadius)
end

function BaseService.isOnTreadmill(player: Player, pos: Vector3): boolean
	local base = bases[player]
	if not base then
		return false
	end
	local tm = BaseConfig.Treadmill
	local lp = base.cf:PointToObjectSpace(pos)
	return math.abs(lp.X - tm.X) <= tm.W / 2 and math.abs(lp.Z - tm.Z) <= tm.D / 2 and lp.Y < 7
end

-- 원숭이 1마리 표시 문구
function BaseService.describe(record): (string, Color3)
	local rarity = MonkeyConfig.Rarities[record.rarity] or MonkeyConfig.Rarities[1]
	local species = MonkeyConfig.Species[record.biome] and MonkeyConfig.Species[record.biome][record.species]
	local mutation = MonkeyConfig.Mutations[record.mutation or 0]
	local pers = MonkeyConfig.Personalities[record.personality]
	local name = (mutation and (mutation.Name .. " ") or "") .. (species and species.Name or "원숭이")
	local kg = species and Format.kg(record.weight, species.BaseKg) or ""
	return ("%s · %s\n%s · %s"):format(rarity.Name, name, kg, pers and pers.Name or ""), rarity.Color
end

local function spawnBaseMonkey(base, record)
	local species = MonkeyConfig.Species[record.biome][record.species]
	local rarity = MonkeyConfig.Rarities[record.rarity]
	local scale = math.clamp(record.weight ^ (1 / 3), MonkeyConfig.ScaleMin, MonkeyConfig.ScaleMax)
	local model, parts = MonkeyModel.build(base.monkeysFolder, species, {
		scale = scale,
		rarity = record.rarity,
		rarityColor = rarity.Color,
		mutation = record.mutation,
	})
	model.Name = record.id
	model:SetAttribute("OwnerId", base.player.UserId)
	return model, parts
end

-- 모든 원숭이를 수익 순으로 정렬해 보호 구역 → 놀이터 → 보관함에 배치한다
function BaseService.arrange(player: Player)
	local base = bases[player]
	local data = DataService.get(player)
	if not base or not data then
		return
	end
	local list = {}
	for _, rec in data.monkeys do
		table.insert(list, { rec = rec, value = Formula.monkeyIncome(rec, data.facility, data.rebirths) })
	end
	table.sort(list, function(a, b)
		return a.value > b.value
	end)

	local keep = {}
	local total = 0
	for i, item in list do
		local zone
		if i <= Econ.ProtectSlots then
			zone = "protect"
		elseif i <= Econ.ProtectSlots + Econ.PlaySlots then
			zone = "play"
		else
			zone = "storage"
		end
		item.rec.zone = zone
		if zone ~= "storage" then
			local rate = if zone == "protect" then Econ.ProtectRate else 1
			local income = item.value * rate
			total += income
			keep[item.rec.id] = true
			local entry = base.entries[item.rec.id]
			if not entry then
				local model, parts = spawnBaseMonkey(base, item.rec)
				local zr = if zone == "protect" then BaseConfig.ProtectZone else BaseConfig.PlayZone
				local x, z = rectPoint(zr, 2)
				entry = { model = model, parts = parts, rec = item.rec, x = x, z = z, tx = x, tz = z, pauseUntil = 0, zone = zone, phase = rng:NextNumber(0, 6) }
				base.entries[item.rec.id] = entry
			end
			entry.zone = zone
			entry.model:SetAttribute("IncomePerSec", income)
			local text, color = BaseService.describe(item.rec)
			local capped = Formula.isCapped(item.rec, data.facility)
			local zoneText = if zone == "protect" then "🛡 보호 구역" else "놀이터"
			entry.parts.Label.TextColor3 = color
			MonkeyModel.setLabel(entry.parts, ("%s\n<font color='#FFE066'>+%s/초</font> %s%s"):format(text, Format.num(income), zoneText, capped and " <font color='#FF8080'>(고향 시설 없음: 시무룩)</font>" or ""))
		end
	end
	for id, entry in base.entries do
		if not keep[id] then
			entry.model:Destroy()
			base.entries[id] = nil
		end
	end
	local stored = #list - (Econ.ProtectSlots + Econ.PlaySlots)
	player:SetAttribute("IncomePerSec", total)
	player:SetAttribute("Stored", math.max(0, stored))
	player:SetAttribute("MonkeyCount", #list)
	return total
end

-- 원숭이를 기지에 추가 (보관함이 가득 차면 가장 약한 개체가 밀려나지 않도록 거부)
function BaseService.canAccept(player: Player): boolean
	local data = DataService.get(player)
	return data ~= nil and #data.monkeys < Econ.ProtectSlots + Econ.PlaySlots + Econ.StorageSlots
end

function BaseService.addMonkey(player: Player, record)
	local data = DataService.get(player)
	table.insert(data.monkeys, record)
	BaseService.arrange(player)
	local base = bases[player]
	local entry = base and base.entries[record.id]
	return entry
end

-- 기지 안 자유 이동 (서버, 0.1초 간격)
local function roamTick(dt: number)
	local now = os.clock()
	local R = MonkeyConfig.Roam
	for _, base in bases do
		for _, e in base.entries do
			local zr = if e.zone == "protect" then BaseConfig.ProtectZone else BaseConfig.PlayZone
			local dx, dz = e.tx - e.x, e.tz - e.z
			local dist = math.sqrt(dx * dx + dz * dz)
			local moving = false
			if now < e.pauseUntil then
				-- 쉬는 중
			elseif dist < 0.4 then
				e.pauseUntil = now + rng:NextNumber(R.PauseMin, R.PauseMax)
				local poses = { "Sit", "Scratch", "Rest", "Eat", "Cheer" }
				MonkeyModel.setPose(e.parts, poses[rng:NextInteger(1, #poses)])
				e.tx, e.tz = rectPoint(zr, 2)
			else
				local step = math.min(dist, R.Speed * dt)
				e.x += dx / dist * step
				e.z += dz / dist * step
				moving = true
				MonkeyModel.setPose(e.parts, if math.floor((now + e.phase) * 4) % 2 == 0 then "FlailA" else "Rest")
			end
			local hop = if moving then math.abs(math.sin((now + e.phase) * 9)) * 0.6 else 0
			local feet = (base.cf * CFrame.new(e.x, 0.55 + hop, e.z)).Position
			local look = if moving then base.cf:VectorToWorldSpace(Vector3.new(dx, 0, dz)) else base.cf.LookVector * -1
			MonkeyModel.placeAt(e.model, e.parts, feet, look)
		end
	end
end

function BaseService.init()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= MonkeyConfig.Roam.TickSeconds then
			roamTick(acc)
			acc = 0
		end
	end)
	Players.PlayerRemoving:Connect(BaseService.remove)
end

return BaseService
