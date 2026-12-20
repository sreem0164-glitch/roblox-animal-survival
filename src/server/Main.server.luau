-- 🐒 원숭이 훔치기! 서버 시작점 (Prototype 1)
-- 이 프로젝트는 생존 게임 스크립트를 포함하지 않는다 (생존 게임은 archive/survival 에 보관).
local Players = game:GetService("Players")

local Services = script.Parent.Services
local DataService = require(Services.DataService)
local MapService = require(Services.MapService)
local BaseService = require(Services.BaseService)
local WildService = require(Services.WildService)
local GuardianService = require(Services.GuardianService)
local EconomyService = require(Services.EconomyService)
local MovementService = require(Services.MovementService)
local CarryService = require(Services.CarryService)
local RecallService = require(Services.RecallService)
local Remotes = require(Services.Remotes)

local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)

Players.CharacterAutoLoads = false

MapService.init()
BaseService.init()
WildService.init()
GuardianService.init()
GuardianService.setHooks({
	carryingFrom = CarryService.carryingFrom,
	onCatch = function(player: Player, guardianName: string)
		CarryService.fail(player, ("%s에게 잡혔다 (러닝머신으로 야생 속도를 올리면 따돌릴 수 있다)"):format(guardianName))
		MovementService.stun(player, GameConfig.StunSeconds)
	end,
	onEscape = function(player: Player, guardianName: string)
		Remotes.notify(player, ("💨 %s을(를) 따돌렸다!"):format(guardianName), "good")
		local Econ = require(game:GetService("ReplicatedStorage").Shared.Config.EconomyConfig)
		EconomyService.awardXP(player, Econ.XpEscapeSeconds, "추격 탈출")
	end,
})
CarryService.init()
EconomyService.init()
MovementService.init()
RecallService.init()
DataService.init()

local function onCharacter(player: Player, character: Model)
	-- 기지 귀환 지점에서 시작
	task.defer(function()
		local cf = BaseService.recallCFrame(player)
		if cf and character.Parent then
			character:PivotTo(cf)
		end
	end)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid then
		humanoid.WalkSpeed = GameConfig.HubWalkSpeed
		humanoid.Died:Connect(function()
			task.wait(Players.RespawnTime)
			if player.Parent == Players then
				player:LoadCharacter()
			end
		end)
	end
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("Loading", true)
	local data = DataService.load(player)
	if player.Parent ~= Players then
		-- 불러오는 동안 나갔다: 잠금을 풀어 둔다
		if data then
			DataService.release(player)
		end
		return
	end
	if not data then
		player:Kick("데이터를 불러오지 못했다. 잠시 후 다시 들어와 주세요.")
		return
	end
	local base = BaseService.assign(player)
	if not base then
		player:Kick("서버에 빈 기지가 없다.")
		return
	end
	EconomyService.hookBase(player)
	player:SetAttribute("RecallReadyAt", 0)
	player:SetAttribute("Carrying", false)
	player:SetAttribute("Chased", false)
	player:SetAttribute("Loading", false)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	player:LoadCharacter()
	if not DataService.isSaveable(player) then
		Remotes.notify(player, "⚠ 저장 꺼짐 모드: 이 세션의 진행은 저장되지 않는다 (Studio API 접근 확인)", "warn")
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayerAdded, p)
end

Players.PlayerRemoving:Connect(function(player)
	-- CarryService 등 각 서비스의 PlayerRemoving이 먼저 정리한 뒤 저장되도록 한 프레임 늦춘다
	task.defer(function()
		DataService.release(player)
	end)
end)

print(("[%s] %s 서버 시작"):format(GameConfig.Title, GameConfig.Version))
