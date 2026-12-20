--[[
	원숭이 AI (서버)

	플레이어를 공격하는 몬스터가 아니라 '도둑'이다.
	요새 → 정찰 나무 → 나무 위에서 지켜보기 → 박수 3번 → 상자로 달려들기
	→ 벽이 있으면 타고 넘기 → 상자 뒤지기 → 자루를 들고 도망 → 요새

	플레이어가 할 수 있는 것
	- 상자 근처를 지키면 원숭이가 습격하지 못하고 기다리다 포기한다
	- 달려오거나 상자를 뒤지는 원숭이를 잡으면 빈손으로 쫓아낸다
	- 도망치는 원숭이를 잡으면 자루를 떨어뜨린다 (주워 담기)
	- 요새까지 가져갔으면 요새 보관함에서 되찾을 수 있다

	이동은 물리(Humanoid) 대신 직접 위치를 계산한다(키네마틱).
	벽 타기를 정확히 제어하기 위해서다.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.MonkeyConfig)
local MonkeyModel = require(script.Parent.MonkeyModel)
local Build = require(script.Parent.Parent.Util.Build)

local MonkeyAI = {}
MonkeyAI.__index = MonkeyAI

local STATE_LABEL = {
	Hidden = "🐒",
	ToScout = "🐒 어슬렁...",
	Perching = "🐒 나무 타는 중",
	Scouting = "👀 지켜보는 중",
	Waiting = "👀 기회를 노리는 중",
	Warning = "👏👏👏",
	Descending = "🐒 내려오는 중",
	Approach = "💨 습격!",
	Stealing = "🫳 뒤지는 중...",
	Fleeing = "🪵 도망!",
	Returning = "💨 도망",
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rotateY(v: Vector3, radians: number): Vector3
	local c, s = math.cos(radians), math.sin(radians)
	return Vector3.new(v.X * c - v.Z * s, 0, v.X * s + v.Z * c)
end

--[[
	deps = {
		parent: Instance,          -- 모델을 넣을 폴더
		hideout: Vector3,
		scoutTrees: { { perchBase: Vector3 } },
		chest: Storage,            -- 기지 보관 상자
		stash: Storage,            -- 요새 보관함
		loot: LootService,
		notify: NotifyService,
	}
]]
function MonkeyAI.new(deps)
	local self = setmetatable({}, MonkeyAI)
	self.deps = deps
	self.model, self.parts = MonkeyModel.build(deps.parent)

	self.pos = deps.hideout
	self.dir = Vector3.new(0, 0, 1)
	self.carry = 0
	self.climb = nil
	self.scoutTree = nil
	self.afterDescend = "Approach"
	self.guardNotified = false

	self.nextJuke = 0
	self.jukeUntil = 0
	self.jukeDir = nil
	self.sidestepUntil = 0
	self.sidestepDir = nil
	self.clapsDone = 0
	self.nextClap = 0

	self.params = RaycastParams.new()
	self.params.FilterType = Enum.RaycastFilterType.Exclude
	self.params.RespectCanCollide = true -- 충돌 없는 파트(잎, 표시용 칸 등)는 무시

	self.nextRaid = os.clock() + Config.FirstRaidDelay
	self:_setState("Hidden")
	self:_render()
	return self
end

-- ── 상태 ──────────────────────────────────────────────

function MonkeyAI:_setState(state: string)
	self.state = state
	self.stateStart = os.clock()
	if Config.ShowStateLabel then
		MonkeyModel.setLabel(self.parts, STATE_LABEL[state] or state)
	end
end

function MonkeyAI:_finishRaid()
	self.carry = 0
	MonkeyModel.setCarry(self.model, self.parts, false)
	self.climb = nil
	self.guardNotified = false
	self.nextRaid = os.clock() + Config.RaidCooldown
	self:_setState("Hidden")
end

-- ── 감지 ──────────────────────────────────────────────

function MonkeyAI:_refreshFilter()
	local list: { Instance } = { self.model, self.deps.loot.folder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	self.params.FilterDescendantsInstances = list
end

-- 원숭이를 잡은 플레이어 (없으면 nil)
function MonkeyAI:_caughtBy(): Player?
	local center = self.pos + Vector3.new(0, MonkeyModel.ROOT_HEIGHT, 0)
	for _, player in Players:GetPlayers() do
		local root = Build.aliveRoot(player)
		if root and (root.Position - center).Magnitude <= Config.CatchRadius then
			return player
		end
	end
	return nil
end

-- 상자 근처에 지키는 사람이 있는가
function MonkeyAI:_isGuarded(): boolean
	if Config.GuardRadius <= 0 then
		return false
	end
	local chestPos = self.deps.chest.position
	for _, player in Players:GetPlayers() do
		local root = Build.aliveRoot(player)
		if root and (flat(root.Position) - flat(chestPos)).Magnitude <= Config.GuardRadius then
			return true
		end
	end
	return false
end

function MonkeyAI:_groundY(at: Vector3): number
	local hit = workspace:Raycast(Vector3.new(at.X, at.Y + 2.5, at.Z), Vector3.new(0, -80, 0), self.params)
	if hit then
		return hit.Position.Y
	end
	return 0
end

function MonkeyAI:_obstacleAhead(dir: Vector3, distance: number, ignore: Instance?)
	local origin = self.pos + Vector3.new(0, 1.2, 0)
	local hit = workspace:Raycast(origin, dir * (distance + 1.3), self.params)
	if not hit then
		return nil
	end
	if hit.Normal.Y > 0.6 then
		return nil -- 경사·바닥은 장애물이 아니다
	end
	if ignore and hit.Instance:IsDescendantOf(ignore) then
		return nil
	end
	return hit
end

-- ── 벽 타기 ───────────────────────────────────────────

-- 장애물의 높이와 두께를 재고, 넘을 수 있으면 벽 타기를 시작한다
function MonkeyAI:_tryStartClimb(hit: RaycastResult, dir: Vector3): boolean
	local part = hit.Instance
	local include = RaycastParams.new()
	include.FilterType = Enum.RaycastFilterType.Include
	include.FilterDescendantsInstances = { part }

	local hitPos = hit.Position
	local function topAt(offset: number): number?
		local p = flat(hitPos) + dir * offset
		local r = workspace:Raycast(Vector3.new(p.X, hitPos.Y + 80, p.Z), Vector3.new(0, -160, 0), include)
		return if r then r.Position.Y else nil
	end

	local topY = topAt(0.3)
	if not topY or topY - self.pos.Y > 30 then
		return false
	end

	local over: number? = nil
	local k = 0.3
	while k <= 16 do
		if not topAt(k) then
			over = k
			break
		end
		k += 0.5
	end
	if not over then
		return false -- 너무 두꺼운 장애물
	end

	local start = flat(hitPos) - dir * 0.9
	self.climb = {
		phase = "up",
		topY = topY + 0.2,
		dir = dir,
		startX = start.X,
		startZ = start.Z,
		overLeft = over + 1.2,
		began = os.clock(),
	}
	self.pos = Vector3.new(start.X, self.pos.Y, start.Z)
	MonkeyModel.setPose(self.parts, "Climb")
	return true
end

function MonkeyAI:_endClimb()
	self.climb = nil
	MonkeyModel.setPose(self.parts, if self.parts.Bag then "Carry" else "Rest")
end

function MonkeyAI:_stepClimb(dt: number)
	local c = self.climb
	local speed = Config.ClimbSpeed
	self.dir = c.dir

	-- 안전장치: 너무 오래 걸리면 반대편 바닥으로 옮긴다
	if os.clock() - c.began > Config.MaxClimbSeconds then
		local p = flat(self.pos) + c.dir * c.overLeft
		local probe = Vector3.new(p.X, c.topY, p.Z)
		self.pos = Vector3.new(p.X, self:_groundY(probe), p.Z)
		self:_endClimb()
		return
	end

	if c.phase == "up" then
		local y = math.min(self.pos.Y + speed * dt, c.topY)
		self.pos = Vector3.new(c.startX, y, c.startZ)
		if y >= c.topY then
			c.phase = "over"
		end
	elseif c.phase == "over" then
		local step = math.min(speed * dt, c.overLeft)
		c.overLeft -= step
		local p = self.pos + c.dir * step
		self.pos = Vector3.new(p.X, c.topY, p.Z)
		if c.overLeft <= 0 then
			c.phase = "down"
		end
	else -- down
		local ground = self:_groundY(self.pos)
		local y = self.pos.Y - speed * 1.6 * dt
		if y <= ground then
			self.pos = Vector3.new(self.pos.X, ground, self.pos.Z)
			self:_endClimb()
		else
			self.pos = Vector3.new(self.pos.X, y, self.pos.Z)
		end
	end
end

-- ── 이동 ──────────────────────────────────────────────

-- 목표로 한 걸음. 도착하면 true.
function MonkeyAI:_moveToward(target: Vector3, speed: number, dt: number, arriveRadius: number, ignore: Instance?): boolean
	if self.climb then
		self:_stepClimb(dt)
		return false
	end

	local toTarget = flat(target - self.pos)
	local distance = toTarget.Magnitude
	if distance <= arriveRadius then
		return true
	end

	local now = os.clock()
	local dir = toTarget.Unit
	if now < self.sidestepUntil and self.sidestepDir then
		dir = self.sidestepDir
	elseif now < self.jukeUntil and self.jukeDir then
		dir = self.jukeDir
	end

	local step = math.min(speed * dt, distance)
	local hit = self:_obstacleAhead(dir, step, ignore)
	if hit then
		if not self:_tryStartClimb(hit, dir) then
			-- 넘을 수 없는 장애물: 잠깐 옆으로 비켜 간다
			local side = Vector3.new(-dir.Z, 0, dir.X)
			if math.random() < 0.5 then
				side = -side
			end
			self.sidestepDir = side
			self.sidestepUntil = now + 1.2
		end
		return false
	end

	local nextPos = self.pos + dir * step
	self.pos = Vector3.new(nextPos.X, self:_groundY(nextPos), nextPos.Z)
	self.dir = dir
	return false
end

function MonkeyAI:_render()
	local look = self.dir
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, 1)
	end
	local rootPos = self.pos + Vector3.new(0, MonkeyModel.ROOT_HEIGHT, 0)
	self.model:PivotTo(CFrame.lookAt(rootPos, rootPos + look))
end

-- ── 행동 ──────────────────────────────────────────────

function MonkeyAI:_pickScoutTree()
	local trees = self.deps.scoutTrees
	return trees[math.random(1, #trees)]
end

function MonkeyAI:_faceChest()
	local d = flat(self.deps.chest.position - self.pos)
	if d.Magnitude > 0.01 then
		self.dir = d.Unit
	end
end

function MonkeyAI:_scareAway(player: Player)
	self.deps.notify.all(("%s님이 원숭이를 쫓아냈다!"):format(player.DisplayName), "good")
	MonkeyModel.playSound(self.parts, Config.Sounds.Caught)
	self.climb = nil
	MonkeyModel.setPose(self.parts, "Rest")
	self:_setState("Returning")
end

function MonkeyAI:update(dt: number)
	self:_refreshFilter()

	local now = os.clock()
	local state = self.state
	local elapsed = now - self.stateStart
	local d = self.deps

	if state == "Hidden" then
		if now >= self.nextRaid then
			if d.chest.getWood() >= Config.MinLootToRaid then
				self.scoutTree = self:_pickScoutTree()
				self:_setState("ToScout")
			else
				self.nextRaid = now + 5 -- 훔칠 게 없으면 5초 뒤 다시 본다
			end
		end
	elseif state == "ToScout" then
		-- 정찰 나무 줄기는 장애물로 보지 않는다 (줄기 옆 자리로 가다가 줄기를 계속 다시 타는 것 방지)
		if self:_moveToward(self.scoutTree.perchBase, Config.WalkSpeed, dt, 2.5, self.scoutTree.model) then
			self:_setState("Perching")
		elseif elapsed > Config.StateTimeout then
			self:_setState("Returning")
		end
	elseif state == "Perching" then
		-- 정찰 나무 위로 올라간다
		local base = self.scoutTree.perchBase
		local targetY = base.Y + Config.PerchHeight
		local y = math.min(self.pos.Y + Config.ClimbSpeed * dt, targetY)
		self.pos = Vector3.new(base.X, y, base.Z)
		MonkeyModel.setPose(self.parts, "Climb")
		self:_faceChest()
		if y >= targetY then
			MonkeyModel.setPose(self.parts, "Rest")
			self:_setState("Scouting")
		end
	elseif state == "Scouting" then
		self:_faceChest()
		if elapsed >= Config.ScoutSeconds then
			if self:_isGuarded() then
				if not self.guardNotified then
					self.guardNotified = true
					d.notify.all("👀 원숭이가 나무 위에서 상자를 노리고 있다", "warn")
				end
				self:_setState("Waiting")
			else
				self.clapsDone = 0
				self.nextClap = now
				self:_setState("Warning")
			end
		end
	elseif state == "Waiting" then
		-- 지키는 사람이 있으면 기다린다. 자리를 비우면 바로 박수.
		self:_faceChest()
		if not self:_isGuarded() then
			self.clapsDone = 0
			self.nextClap = now
			self:_setState("Warning")
		elseif elapsed >= Config.GiveUpSeconds then
			d.notify.all("원숭이가 포기하고 돌아갔다", "good")
			self.afterDescend = "Returning"
			self:_setState("Descending")
		end
	elseif state == "Warning" then
		self:_faceChest()
		if now >= self.nextClap then
			if self.clapsDone < Config.ClapCount then
				MonkeyModel.clap(self.parts, Config.Sounds.Clap)
				self.clapsDone += 1
				self.nextClap = now + Config.ClapInterval
				if self.clapsDone == 1 then
					d.notify.all("👏 원숭이가 박수를 친다... 습격이 온다!", "danger")
				end
			else
				self.afterDescend = "Approach"
				self:_setState("Descending")
			end
		end
	elseif state == "Descending" then
		local ground = self:_groundY(self.pos)
		local y = self.pos.Y - Config.ClimbSpeed * 1.6 * dt
		if y <= ground then
			self.pos = Vector3.new(self.pos.X, ground, self.pos.Z)
			MonkeyModel.setPose(self.parts, "Rest")
			self:_setState(self.afterDescend)
		else
			self.pos = Vector3.new(self.pos.X, y, self.pos.Z)
			MonkeyModel.setPose(self.parts, "Climb")
		end
	elseif state == "Approach" then
		local catcher = self:_caughtBy()
		if catcher then
			self:_scareAway(catcher)
		elseif self:_moveToward(d.chest.position, Config.ApproachSpeed, dt, 3.2, d.chest.model) then
			self:_faceChest()
			MonkeyModel.playSound(self.parts, Config.Sounds.Steal)
			self:_setState("Stealing")
		elseif elapsed > Config.StateTimeout then
			self:_setState("Returning")
		end
	elseif state == "Stealing" then
		self:_faceChest()
		local catcher = self:_caughtBy()
		if catcher then
			self:_scareAway(catcher)
		elseif elapsed >= Config.StealSeconds then
			local taken = d.chest.take(Config.MaxStealAmount)
			if taken <= 0 then
				d.notify.all("상자가 비어 있어서 원숭이가 빈손으로 돌아간다", "info")
				self:_setState("Returning")
			else
				self.carry = taken
				MonkeyModel.setCarry(self.model, self.parts, true)
				d.notify.all(("🐒 원숭이가 나무 %d개를 훔쳐 달아난다! 쫓아가!"):format(taken), "danger")
				self.nextJuke = now + 1.5
				self:_setState("Fleeing")
			end
		end
	elseif state == "Fleeing" then
		local catcher = self:_caughtBy()
		if catcher then
			d.loot.drop(self.pos + Vector3.new(0, 1, 0), self.carry)
			d.notify.all(("%s님이 원숭이를 잡았다! 떨어진 나무를 주워라"):format(catcher.DisplayName), "good")
			MonkeyModel.playSound(self.parts, Config.Sounds.Caught)
			self.carry = 0
			MonkeyModel.setCarry(self.model, self.parts, false)
			self.climb = nil
			MonkeyModel.setPose(self.parts, "Rest")
			self:_setState("Returning")
		else
			-- 가끔 옆으로 휙 피한다 (벽을 타는 중에는 안 한다)
			if not self.climb and now >= self.nextJuke then
				local home = flat(d.hideout - self.pos)
				if home.Magnitude > 0.01 then
					local sign = if math.random() < 0.5 then -1 else 1
					self.jukeDir = rotateY(home.Unit, math.rad(Config.JukeAngle) * sign)
					self.jukeUntil = now + Config.JukeDuration
				end
				self.nextJuke = now + Config.JukeIntervalMin + math.random() * (Config.JukeIntervalMax - Config.JukeIntervalMin)
			end
			if self:_moveToward(d.hideout, Config.FleeSpeedWithLoot, dt, 2.0) then
				local stored = d.stash.add(self.carry)
				d.notify.all(("원숭이가 나무 %d개를 요새로 가져갔다. 원숭이 요새에서 되찾을 수 있다"):format(stored), "warn")
				self:_finishRaid()
			end
		end
	elseif state == "Returning" then
		if self:_moveToward(d.hideout, Config.EscapeSpeed, dt, 2.0) then
			self:_finishRaid()
		elseif elapsed > Config.StateTimeout then
			-- 어딘가 끼었으면 요새로 옮긴다
			self.pos = d.hideout
			self:_finishRaid()
		end
	end

	self:_render()

	-- 자세가 프레임마다 바뀌지 않게 팔은 PivotTo로 같이 움직인다
end

function MonkeyAI:getState(): string
	return self.state
end

return MonkeyAI
