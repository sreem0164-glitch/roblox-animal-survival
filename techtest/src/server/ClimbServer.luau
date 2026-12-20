-- 서버 쪽 등반 상태·검증·낙하 판정
-- 캐릭터 이동은 클라이언트가 한다(Roblox 기본 구조). 서버는:
--  1) 클라이언트가 알린 등반 모드(trunk/vine/slide)를 받아 위치가 그럴듯한지 확인
--  2) 수직 속도가 등반속도 상한을 넘는지 기록 (시험 단계: 기록만, 처벌 없음)
--  3) 공중에 뜬 높이를 직접 재서 착지 순간 낙하 규칙을 적용 (판정은 서버)
--  4) 구역에 따라 걷기 속도 설정 (지상 28 / 나무 위 22)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").WTShared
local Config = require(Shared.WTConfig)
local Geometry = require(Shared.Geometry)

local Build = require(script.Parent.Util.Build)
local Remotes = require(script.Parent.Remotes)

local ClimbServer = {}

local C = Config.Climb
local states: { [Player]: any } = {}

local hooks = {
	onLand = function(_p: Player, _drop: number, _onNet: boolean) end,
	onFellInSea = function(_p: Player) end,
}
function ClimbServer.setHooks(h)
	for k, v in h do
		hooks[k] = v
	end
end

local MODES = { none = true, trunk = true, vine = true, slide = true }

local function stateOf(player: Player)
	local st = states[player]
	if not st then
		st = { mode = "none", inAir = false, airMaxY = 0, lastY = nil, lastT = 0, flags = 0 }
		states[player] = st
	end
	return st
end

-- 모드 주장이 위치와 맞는지 대략 확인
local function plausible(mode: string, index: number?, pos: Vector3): boolean
	if mode == "trunk" then
		return Geometry.flatDist(pos) <= Config.TrunkRadius + C.AttachDistance + 4
	elseif mode == "vine" then
		local v = index and Geometry.Vines[index]
		if not v then
			return false
		end
		return (Build.flat(pos) - Build.flat(v.bottom)).Magnitude <= C.VineGrabDistance + 4 and pos.Y >= v.bottom.Y - 6 and pos.Y <= v.top.Y + 10
	elseif mode == "slide" then
		local s = index and Geometry.Slides[index]
		if not s then
			return false
		end
		for _, p in s.points do
			if (p - pos).Magnitude < 14 then
				return true
			end
		end
		return false
	end
	return true
end

local function onMode(player: Player, arg)
	if typeof(arg) ~= "table" then
		return
	end
	local mode, index = arg.mode, arg.index
	if typeof(mode) ~= "string" or not MODES[mode] then
		return
	end
	if index ~= nil and typeof(index) ~= "number" then
		return
	end
	local root = Build.aliveRoot(player)
	if not root then
		return
	end
	local st = stateOf(player)
	if not plausible(mode, index, root.Position) then
		st.flags += 1
		player:SetAttribute("SpeedFlags", st.flags)
		warn(("[ClimbServer] %s: 위치와 맞지 않는 등반 모드 %s"):format(player.Name, mode))
	end
	st.mode = mode
	st.index = index
	st.lastY = nil -- 모드가 바뀌는 순간(발판으로 올라서기 등)의 위치 보정은 속도 검사에서 제외
	player:SetAttribute("ClimbMode", mode)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundBelow(character: Model, pos: Vector3): RaycastResult?
	rayParams.FilterDescendantsInstances = { character }
	return Workspace:Raycast(pos, Vector3.new(0, -4.2, 0), rayParams)
end

local function tick(dt: number)
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local root, humanoid = Build.aliveRoot(player)
		local st = stateOf(player)
		if not root or not humanoid then
			st.inAir = false
			st.lastY = nil
			continue
		end
		local pos = root.Position
		local character = player.Character :: Model

		-- 바다
		if pos.Y < -6 then
			hooks.onFellInSea(player)
			st.inAir = false
			continue
		end

		-- 걷기 속도 [확정]: 지상 28 / 나무 위 22
		local walk = if pos.Y < Config.GroundMaxY then Config.GroundWalkSpeed else Config.TreeWalkSpeed
		if humanoid.WalkSpeed ~= walk then
			humanoid.WalkSpeed = walk
		end

		-- 수직 속도 검증 (0.5초 창)
		if st.lastY and now - st.lastT >= 0.5 then
			local vy = (pos.Y - st.lastY) / (now - st.lastT)
			local speed = player:GetAttribute("ClimbSpeed") or C.BaseSpeed
			if (st.mode == "trunk" or st.mode == "vine") and vy > speed * C.ServerSpeedTolerance + 3 then
				st.flags += 1
				player:SetAttribute("SpeedFlags", st.flags)
			elseif st.mode == "none" and vy > 60 then
				-- 점프대 없이 빠르게 솟구침 (시험: 기록만)
				st.flags += 1
				player:SetAttribute("SpeedFlags", st.flags)
			end
			st.lastY, st.lastT = pos.Y, now
		elseif not st.lastY then
			st.lastY, st.lastT = pos.Y, now
		end

		-- 낙하 측정
		local hit = if st.mode == "none" then groundBelow(character, pos) else nil
		local supported = st.mode ~= "none" or hit ~= nil
		if not supported then
			if not st.inAir then
				st.inAir = true
				st.airMaxY = pos.Y
			end
			st.airMaxY = math.max(st.airMaxY, pos.Y)
			player:SetAttribute("FallDrop", math.floor(st.airMaxY - pos.Y))
		elseif st.inAir then
			st.inAir = false
			local drop = st.airMaxY - pos.Y
			player:SetAttribute("FallDrop", 0)
			if st.mode ~= "none" then
				-- 떨어지다 덩굴/기둥을 잡았다: 구조 성공, 불이익 없음
				if drop >= Config.Fall.WarnDrop and player:GetAttribute("Carrying") then
					Remotes.notify(player, "🌿 덩굴을 잡았다! 안전", "good")
				end
			else
				local onNet = hit ~= nil and hit.Instance:GetAttribute("LeafNet") == true
				hooks.onLand(player, drop, onNet)
			end
		end
	end
end

function ClimbServer.init()
	Remotes.onAction("ClimbMode", onMode, 0)
	RunService.Heartbeat:Connect(tick)
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
	end)
end

function ClimbServer.reset(player: Player)
	local st = stateOf(player)
	st.mode = "none"
	st.inAir = false
	st.lastY = nil
	player:SetAttribute("ClimbMode", "none")
	player:SetAttribute("FallDrop", 0)
end

return ClimbServer
