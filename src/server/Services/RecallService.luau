-- 무료 기지 귀환 [확정]: 쿨다운 90초, 준비 2초(테스트)
-- 사용 불가: 원숭이 운반 중, 수호자 추격 중, 타인 원숭이 훔치는 중(프로토타입 2)
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)

local Build = require(script.Parent.Parent.Util.Build)
local BaseService = require(script.Parent.BaseService)
local GuardianService = require(script.Parent.GuardianService)
local Remotes = require(script.Parent.Remotes)

local RecallService = {}

local cfg = GameConfig.Recall
local channeling: { [Player]: boolean } = {}

local function blockedReason(player: Player): string?
	if player:GetAttribute("Carrying") then
		return "원숭이를 들고 있을 때는 귀환할 수 없다"
	end
	if player:GetAttribute("Chased") or GuardianService.isChasing(player) then
		return "수호자에게 쫓기는 중에는 귀환할 수 없다"
	end
	if player:GetAttribute("Stealing") then
		return "남의 원숭이를 데려가는 중에는 귀환할 수 없다"
	end
	return nil
end

function RecallService.request(player: Player)
	if channeling[player] then
		return
	end
	local root = Build.aliveRoot(player)
	if not root or not BaseService.get(player) then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local readyAt = player:GetAttribute("RecallReadyAt") or 0
	if now < readyAt then
		Remotes.notify(player, ("귀환 대기 중: %d초 남음"):format(math.ceil(readyAt - now)), "warn")
		return
	end
	local reason = blockedReason(player)
	if reason then
		Remotes.notify(player, reason, "warn")
		return
	end
	if BaseService.isInside(player, root.Position) then
		Remotes.notify(player, "이미 기지 안이다", "info")
		return
	end

	channeling[player] = true
	local startPos = root.Position
	local endsAt = now + cfg.ChannelSeconds
	player:SetAttribute("RecallChannelEnd", endsAt)
	Remotes.fx("recallStart", startPos, cfg.ChannelSeconds)

	task.spawn(function()
		local cancel: string? = nil
		while Workspace:GetServerTimeNow() < endsAt do
			task.wait(0.1)
			local r = Build.aliveRoot(player)
			if player.Parent ~= Players or not r then
				cancel = "쓰러졌다"
				break
			end
			cancel = blockedReason(player)
			if cancel then
				break
			end
			if cfg.CancelOnMove and (Build.flat(r.Position) - Build.flat(startPos)).Magnitude > 4 then
				cancel = "움직여서 귀환이 취소됐다"
				break
			end
		end
		channeling[player] = nil
		if player.Parent ~= Players then
			return
		end
		player:SetAttribute("RecallChannelEnd", nil)
		if cancel then
			Remotes.notify(player, "귀환 취소: " .. cancel, "warn")
			return
		end
		local target = BaseService.recallCFrame(player)
		local char = player.Character
		if not target or not char then
			return
		end
		local from = (char:GetPivot()).Position
		char:PivotTo(target)
		player:SetAttribute("RecallReadyAt", Workspace:GetServerTimeNow() + cfg.Cooldown)
		Remotes.fx("recall", from, nil)
		Remotes.fx("recall", target.Position, nil)
	end)
end

function RecallService.init()
	Remotes.onAction("Recall", RecallService.request)
	Players.PlayerRemoving:Connect(function(p)
		channeling[p] = nil
	end)
end

return RecallService
