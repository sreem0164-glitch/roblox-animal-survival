-- 서식지 수호자: 잠듦 → 깨어남(! 표시·점프) → 추격 → 잡음/포기 → 둥지 복귀
-- 서식지마다 1마리. 이동은 서버에서 PivotTo로 한다(물리 없음).
-- 운반 중인 플레이어만 쫓는다. 동시에 여러 명이 훔치면 가장 가까운 운반자를 다음 대상으로 고른다.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Econ = require(Shared.Config.EconomyConfig)
local Biomes = require(Shared.Config.BiomeConfig)
local Formula = require(Shared.Formula)

local Build = require(script.Parent.Parent.Util.Build)
local GuardianModel = require(script.Parent.Parent.Models.GuardianModel)
local MapService = require(script.Parent.MapService)
local Remotes = require(script.Parent.Remotes)

local GuardianService = {}

-- Main에서 연결: 순환 require를 피한다
local hooks = {
	carryingFrom = function(_player: Player): string?
		return nil
	end, -- 운반 중인 원숭이의 서식지 Id
	onCatch = function(_player: Player, _guardianName: string) end,
	onEscape = function(_player: Player, _guardianName: string) end,
}

function GuardianService.setHooks(h)
	for k, v in h do
		hooks[k] = v
	end
end

local guardians: { [string]: any } = {}
GuardianService.Guardians = guardians

local STATE_TEXT = {
	sleep = "💤",
	wake = "❗",
	chase = "😡",
	back = "😤",
}

local function setState(g, state: string)
	g.state = state
	g.stateAt = os.clock()
	g.parts.Status.Text = STATE_TEXT[state] or ""
	g.model:SetAttribute("State", state)
	g.model:SetAttribute("TargetId", if g.target then g.target.UserId else 0)
	if GameConfig.Debug.ShowGuardianState then
		g.parts.Label.Text = ("%s <font size='14'>[%s]</font>"):format(g.biome.Guardian.Name, state)
	end
	GuardianModel.setSleeping(g.parts, state == "sleep")
end

local function setChased(player: Player?, value: boolean)
	if player and player.Parent == Players then
		player:SetAttribute("Chased", value)
	end
end

local function groundY(g): number
	return if g.biome.Guardian.FlyHeight then g.biome.Guardian.FlyHeight + g.scale else 1.2 * g.scale
end

local function place(g, pos: Vector3, look: Vector3?, hop: number?)
	g.pos = Vector3.new(pos.X, 0, pos.Z)
	local p = g.pos + Vector3.new(0, groundY(g) + (hop or 0), 0)
	local dir = look or g.look
	if dir.Magnitude > 0.01 then
		g.look = Vector3.new(dir.X, 0, dir.Z).Unit
	end
	g.model:PivotTo(CFrame.lookAt(p, p + g.look))
end

local function nearestCarrier(g): Player?
	local best, bestD = nil, math.huge
	for _, player in Players:GetPlayers() do
		if hooks.carryingFrom(player) == g.biome.Id then
			local root = Build.aliveRoot(player)
			if root and MapService.inBiome(g.biome, root.Position, g.biome.Guardian.LeashExtra) then
				local d = (Build.flat(root.Position) - g.pos).Magnitude
				if d < bestD then
					best, bestD = player, d
				end
			end
		end
	end
	return best
end

-- 원숭이를 집어 든 순간 호출
function GuardianService.alert(biomeId: string, player: Player)
	local g = guardians[biomeId]
	if not g then
		return
	end
	if g.state == "sleep" or g.state == "back" then
		g.target = player
		setState(g, "wake")
		Remotes.fx("wake", g.pos + Vector3.new(0, groundY(g) + 3, 0), g.biome.Guardian.Name)
		Remotes.notify(player, ("⚠ %s이(가) 깨어났다! 기지까지 도망쳐라"):format(g.biome.Guardian.Name), "warn")
		local root = Build.aliveRoot(player)
		local mySpeed = player:GetAttribute("Speed") or Econ.SpeedBase
		if root and mySpeed < g.speed then
			Remotes.notify(player, ("%s이(가) 너보다 빠르다 (수호자 %.1f > 나 %.1f). 러닝머신으로 속도를 올려라"):format(g.biome.Guardian.Name, g.speed, mySpeed), "warn")
		end
	end
end

function GuardianService.isChasing(player: Player): boolean
	for _, g in guardians do
		if g.target == player and (g.state == "wake" or g.state == "chase") then
			return true
		end
	end
	return false
end

local function endChase(g, escaped: boolean)
	local target = g.target
	g.target = nil
	setChased(target, false)
	if escaped and target and hooks.carryingFrom(target) == g.biome.Id then
		hooks.onEscape(target, g.biome.Guardian.Name)
	end
	-- 다른 운반자가 있으면 이어서 쫓는다
	local nextTarget = nearestCarrier(g)
	if nextTarget and nextTarget ~= target then
		g.target = nextTarget
		setState(g, "chase")
		g.chaseStart = os.clock()
		setChased(nextTarget, true)
		return
	end
	setState(g, "back")
end

local function tickGuardian(g, dt: number, t: number)
	local cfg = g.biome.Guardian
	local now = os.clock()
	if g.state == "sleep" then
		GuardianModel.animate(g.parts, t, 0)
		return
	end
	if g.state == "wake" then
		-- 깨어나는 연출: 제자리 점프 2번
		local k = (now - g.stateAt) / cfg.WakeSeconds
		local hop = math.abs(math.sin(k * math.pi * 2)) * 2.5
		local look = g.look
		local root = g.target and Build.aliveRoot(g.target)
		if root then
			look = Build.flat(root.Position) - g.pos
		end
		place(g, g.pos, look, hop)
		GuardianModel.animate(g.parts, t, 1)
		if now - g.stateAt >= cfg.WakeSeconds then
			if g.target and hooks.carryingFrom(g.target) == g.biome.Id then
				setState(g, "chase")
				g.chaseStart = now
				setChased(g.target, true)
			else
				endChase(g, false)
			end
		end
		return
	end
	if g.state == "chase" then
		local player = g.target
		local root = player and Build.aliveRoot(player)
		if not player or not root or hooks.carryingFrom(player) ~= g.biome.Id then
			-- 운반이 끝났다(기지 도착·실패·퇴장): 탈출 보상 없음
			endChase(g, false)
			return
		end
		if not MapService.inBiome(g.biome, root.Position, cfg.LeashExtra) or now - g.chaseStart >= cfg.GiveUpSeconds then
			endChase(g, true)
			return
		end
		local mult = 1
		local patch = MapService.patchAt(g.biome, g.pos)
		if patch == "Water" and cfg.WaterSpeedMult then
			mult = cfg.WaterSpeedMult
		elseif patch == "Mud" and cfg.MudSpeedMult then
			mult = cfg.MudSpeedMult
		end
		local to = Build.flat(root.Position) - g.pos
		local dist = to.Magnitude
		-- 몸이 커도 판정은 입(정면 끝) 기준 반경으로 한다
		local mouth = g.pos + g.look * ((cfg.MouthOffset or 0) * g.scale)
		if (Build.flat(root.Position) - mouth).Magnitude <= cfg.CatchRadius or dist <= cfg.CatchRadius then
			g.target = nil
			setChased(player, false)
			Remotes.fx("catch", root.Position, cfg.Name)
			hooks.onCatch(player, cfg.Name)
			setState(g, "back")
			return
		end
		local step = math.min(dist, g.speed * mult * dt)
		place(g, g.pos + to.Unit * step, to, 0)
		GuardianModel.animate(g.parts, t, 1)
		return
	end
	if g.state == "back" then
		local to = g.home - g.pos
		local dist = to.Magnitude
		if dist < 1 then
			place(g, g.home, g.look, 0)
			setState(g, "sleep")
			return
		end
		local step = math.min(dist, g.speed * 0.6 * dt)
		place(g, g.pos + to.Unit * step, to, 0)
		GuardianModel.animate(g.parts, t, 0.4)
	end
end

function GuardianService.init()
	for _, biome in Biomes do
		local folder = MapService.BiomeFolders[biome.Id]
		local scale = biome.Guardian.Scale or 1
		local model, parts = GuardianModel.build(folder, biome.Guardian.Kind, biome.Guardian.Name, scale)
		model:SetAttribute("Kind", biome.Guardian.Kind)
		model:SetAttribute("DisplayName", biome.Guardian.Name)
		local home = Build.flat(MapService.nestCenter(biome))
		local g = {
			biome = biome,
			model = model,
			parts = parts,
			home = home,
			pos = home,
			look = -MapService.biomeDir(biome),
			speed = Formula.guardianSpeed(biome),
			scale = scale,
			state = "sleep",
			stateAt = 0,
			target = nil :: Player?,
			chaseStart = 0,
		}
		parts.Label.Text = biome.Guardian.Name
		place(g, home, g.look, 0)
		setState(g, "sleep")
		guardians[biome.Id] = g
	end
	local t = 0
	RunService.Heartbeat:Connect(function(dt)
		t += dt
		for _, g in guardians do
			tickGuardian(g, dt, t)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, g in guardians do
			if g.target == player then
				g.target = nil
				setState(g, "back")
			end
		end
	end)
end

return GuardianService
