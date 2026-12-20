-- 이동속도 판정 (서버 권한)
--  - 기지 구역(광장·기지 고리·공용 통로): 28 고정 [확정]
--  - 야생: 민첩으로 성장한 속도
--  - 남의 원숭이 운반 중: 어느 구역이든 22.4 [확정] (프로토타입 2 약탈에서 사용)
--  - 기절: 0
-- 서식지 첫 방문 보상, 기지 바나나 충전도 여기서 한다.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Econ = require(Shared.Config.EconomyConfig)
local Biomes = require(Shared.Config.BiomeConfig)
local Formula = require(Shared.Formula)

local Build = require(script.Parent.Parent.Util.Build)
local DataService = require(script.Parent.DataService)
local BaseService = require(script.Parent.BaseService)
local MapService = require(script.Parent.MapService)
local EconomyService = require(script.Parent.EconomyService)
local Remotes = require(script.Parent.Remotes)

local MovementService = {}

local stunUntil: { [Player]: number } = {}

function MovementService.stun(player: Player, seconds: number)
	stunUntil[player] = os.clock() + seconds
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local label = Build.label(head, 2.5, 120, 50, 80)
		label.Text = "💫 기절!"
		label.TextColor3 = Color3.fromRGB(255, 230, 120)
		task.delay(seconds, function()
			if label.Parent then
				label.Parent:Destroy()
			end
		end)
	end
	MovementService.apply(player)
end

function MovementService.isStunned(player: Player): boolean
	return (stunUntil[player] or 0) > os.clock()
end

function MovementService.zoneOf(pos: Vector3): (string, any)
	if MapService.inHub(pos) then
		return "hub", nil
	end
	for _, b in Biomes do
		if MapService.inBiome(b, pos) then
			return "biome", b
		end
	end
	return "wild", nil
end

function MovementService.apply(player: Player)
	local root, humanoid = Build.aliveRoot(player)
	local data = DataService.get(player)
	if not root or not humanoid or not data then
		return
	end
	local zone, biome = MovementService.zoneOf(root.Position)
	local speed
	if MovementService.isStunned(player) then
		speed = 0
	elseif player:GetAttribute("CarryingStolen") then
		speed = GameConfig.StolenCarryWalkSpeed
	elseif zone == "hub" then
		speed = GameConfig.HubWalkSpeed
	else
		speed = Formula.speed(data.agility)
	end
	if math.abs(humanoid.WalkSpeed - speed) > 0.05 then
		humanoid.WalkSpeed = speed
	end
	local zoneName = if zone == "hub" then "기지 구역" elseif biome then biome.Name else "야생"
	if player:GetAttribute("ZoneName") ~= zoneName then
		player:SetAttribute("ZoneName", zoneName)
	end
	player:SetAttribute("CurrentSpeed", speed)

	-- 서식지 첫 방문 보상
	if biome and not data.visited[biome.Id] then
		data.visited[biome.Id] = true
		Remotes.notify(player, ("🗺 새 서식지 발견: %s!"):format(biome.Name), "good")
		EconomyService.awardXP(player, Econ.XpNewBiomeSeconds, "새 서식지")
	end

	-- 내 기지 안에 들어오면 바나나 충전
	if data.bananas < Econ.BananaMax and BaseService.isInside(player, root.Position) then
		data.bananas = Econ.BananaMax
		player:SetAttribute("Bananas", data.bananas)
		Remotes.floatTo(player, root.Position + Vector3.new(0, 4, 0), "🍌 바나나 충전!", Color3.fromRGB(255, 230, 80), 1)
	end
end

function MovementService.init()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			MovementService.apply(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		stunUntil[p] = nil
	end)
end

return MovementService
