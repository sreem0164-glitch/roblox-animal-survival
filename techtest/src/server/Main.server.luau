-- 세계수 기술 시험 서버 진입점
-- 평지 프로토타입(src/)과 별개. 저장 없음, 경제·상점·과금 없음.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")

local Shared = game:GetService("ReplicatedStorage").WTShared
local Config = require(Shared.WTConfig)
local Geometry = require(Shared.Geometry)

local Build = require(script.Parent.Util.Build)
local Remotes = require(script.Parent.Remotes)
local WorldBuilder = require(script.Parent.WorldBuilder)
local Monkeys = require(script.Parent.Monkeys)
local Toucans = require(script.Parent.Toucans)
local ClimbServer = require(script.Parent.ClimbServer)

local root, bases = WorldBuilder.build()

-- 플레이어끼리 몸이 막히지 않게 (등반 경로에서 서로 밀어내는 문제 방지)
local GROUP = "WTPlayers"
pcall(function()
	PhysicsService:RegisterCollisionGroup(GROUP)
end)
PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
-- 등반·미끄럼 중에는 경로를 따라 움직이므로 지형과 부딪히지 않게 (클라이언트가 자기 캐릭터에 잠시 적용)
local CLIMB_GROUP = "WTClimber"
pcall(function()
	PhysicsService:RegisterCollisionGroup(CLIMB_GROUP)
end)
PhysicsService:CollisionGroupSetCollidable(CLIMB_GROUP, "Default", false)
PhysicsService:CollisionGroupSetCollidable(CLIMB_GROUP, GROUP, false)
PhysicsService:CollisionGroupSetCollidable(CLIMB_GROUP, CLIMB_GROUP, false)

local function setSignText(i: number, text: string)
	for _, d in bases[i].sign:GetDescendants() do
		if d:IsA("TextLabel") then
			d.Text = text
		end
	end
end

-- 기지 배정 (12칸)
local baseOf: { [Player]: number } = {}
local function assignBase(player: Player): number?
	local used = {}
	for _, i in baseOf do
		used[i] = true
	end
	for i = 1, Config.BaseSockets do
		if not used[i] then
			baseOf[player] = i
			player:SetAttribute("BaseIndex", i)
			setSignText(i, ("기지 %d · %s"):format(i, player.DisplayName))
			return i
		end
	end
	return nil
end

local function spawnCFrame(player: Player): CFrame
	local i = baseOf[player]
	if i then
		local c = Geometry.baseCenter(i)
		local inward = -Geometry.polar(Geometry.baseAngle(i), 1, 0)
		local p = c + inward * 18 + Vector3.new(0, 4, 0)
		return CFrame.lookAt(p, p + inward)
	end
	local p = Vector3.new(0, 4, Config.PlazaOuter - 20)
	return CFrame.lookAt(p, Vector3.new(0, 4, 0))
end

local function onCharacter(player: Player, character: Model)
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = GROUP
		end
	end
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and d.CollisionGroup ~= CLIMB_GROUP then
			d.CollisionGroup = GROUP
		end
	end)
	ClimbServer.reset(player)
	local hrp = character:WaitForChild("HumanoidRootPart", 10)
	if hrp then
		task.wait()
		character:PivotTo(spawnCFrame(player))
	end
end

Players.PlayerAdded:Connect(function(player)
	player.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Invisicam
	player:SetAttribute("ClimbSpeed", Config.Climb.BaseSpeed)
	player:SetAttribute("Successes", 0)
	player:SetAttribute("Tutorial", true)
	player:SetAttribute("SpeedFlags", 0)
	assignBase(player)
	player.CharacterAdded:Connect(function(ch)
		onCharacter(player, ch)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end)
Players.PlayerRemoving:Connect(function(player)
	local i = baseOf[player]
	baseOf[player] = nil
	if i then
		setSignText(i, "기지 " .. i)
	end
end)

-- 모듈 연결
Monkeys.setHooks({
	baseCenter = function(p: Player): Vector3?
		local i = baseOf[p]
		return i and Geometry.baseCenter(i)
	end,
	onPickup = function(p: Player, floorId: number)
		if floorId == 1 then
			Toucans.alert(p)
		end
	end,
	onCarryEnd = function(_p: Player) end,
})
Toucans.setHooks({
	isCarryingFloor1 = function(p: Player): boolean
		return Monkeys.carryFloor(p) == 1
	end,
	onCatch = function(p: Player)
		Monkeys.fail(p, "큰부리새의 급강하에 잡혔다 (빨간 원이 보이면 옆으로 피하자)")
	end,
})
ClimbServer.setHooks({
	onLand = function(p: Player, drop: number, onNet: boolean)
		Monkeys.onLand(p, drop, onNet)
	end,
	onFellInSea = function(p: Player)
		Monkeys.fail(p, "바다에 빠졌다")
		local r = Build.aliveRoot(p)
		if r and p.Character then
			p.Character:PivotTo(spawnCFrame(p))
			r.AssemblyLinearVelocity = Vector3.zero
		end
		ClimbServer.reset(p)
	end,
})

Monkeys.init()
Toucans.init(root)
ClimbServer.init()

-- 시험용 디버그 동작 (조작감 비교용. 정식 게임에는 없음)
local TELEPORTS = {
	ground = function(p: Player)
		return spawnCFrame(p)
	end,
	f1 = function()
		local pos = Geometry.polar(100, 120, Config.Floors[1].Y + 4)
		return CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0))
	end,
	f2 = function()
		local pos = Geometry.polar(100, 110, Config.Floors[2].Y + 4)
		return CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0))
	end,
	sprout = function()
		local pos = Geometry.polar(Config.Sprout.Angles[2], 112, Config.Sprout.Y + 4)
		return CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0))
	end,
	trunk = function()
		-- 기둥 바로 앞 지상 (등반 시작 연습)
		local pos = Geometry.polar(60, Config.TrunkRadius + 6, 4)
		return CFrame.lookAt(pos, Vector3.new(0, 4, 0))
	end,
}

Remotes.onAction("SetSpeed", function(player, v)
	if typeof(v) ~= "number" or not table.find(Config.Climb.SpeedPresets, v) then
		return
	end
	player:SetAttribute("ClimbSpeed", v)
	Remotes.notify(player, ("등반 속도 %d (새싹 약 %.1f초 / 1층 약 %.1f초 / 2층 약 %.1f초)"):format(v :: number, Config.Sprout.Y / v, Config.Floors[1].Y / v, Config.Floors[2].Y / v), "info")
end, 0.2)

Remotes.onAction("Teleport", function(player, where)
	local fn = typeof(where) == "string" and TELEPORTS[where]
	if not fn then
		return
	end
	local r = Build.aliveRoot(player)
	if not r or not player.Character then
		return
	end
	ClimbServer.reset(player)
	player.Character:PivotTo(fn(player))
	r.AssemblyLinearVelocity = Vector3.zero
end, 0.5)

Remotes.onAction("ResetTutorial", function(player)
	Monkeys.fail(player, "튜토리얼 초기화")
	player:SetAttribute("Successes", 0)
	player:SetAttribute("Tutorial", true)
	player:SetAttribute("Floor2Reward", nil)
	Remotes.notify(player, "튜토리얼 상태로 초기화 (첫 운반 보호 다시 적용)", "info")
end, 1)

print(("[%s] 준비 완료. 기지 %d칸, 덩굴 %d, 미끄럼틀 %d"):format(Config.Title, #bases, #Geometry.Vines, #Geometry.Slides))
