-- 기술 시험용 원격 이벤트 (평지 프로토타입의 Remotes와 이름이 겹치지 않게 WTRemotes)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Remotes = {}

local folder = Instance.new("Folder")
folder.Name = "WTRemotes"
folder.Parent = ReplicatedStorage

local function make(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = folder
	return r
end

Remotes.Notify = make("Notify") -- (text, kind)
Remotes.Fx = make("Fx") -- (kind, pos, extra)
Remotes.Action = make("Action") -- 클라 → 서버 (name, arg)

function Remotes.notify(player: Player?, text: string, kind: string?)
	if player then
		Remotes.Notify:FireClient(player, text, kind or "info")
	else
		Remotes.Notify:FireAllClients(text, kind or "info")
	end
end

function Remotes.fx(kind: string, pos: Vector3, extra: any?)
	Remotes.Fx:FireAllClients(kind, pos, extra)
end

function Remotes.fxTo(player: Player, kind: string, pos: Vector3, extra: any?)
	Remotes.Fx:FireClient(player, kind, pos, extra)
end

local handlers = {}
local lastCall: { [Player]: { [string]: number } } = {}

-- minInterval: 같은 액션 최소 간격(초)
function Remotes.onAction(name: string, fn: (Player, any) -> (), minInterval: number?)
	handlers[name] = { fn = fn, gap = minInterval or 0.05 }
end

Remotes.Action.OnServerEvent:Connect(function(player: Player, name: any, arg: any)
	if typeof(name) ~= "string" then
		return
	end
	local h = handlers[name]
	if not h or player.Parent ~= Players then
		return
	end
	local per = lastCall[player]
	if not per then
		per = {}
		lastCall[player] = per
	end
	local now = os.clock()
	if (per[name] or 0) + h.gap > now then
		return
	end
	per[name] = now
	h.fn(player, arg)
end)

Players.PlayerRemoving:Connect(function(p)
	lastCall[p] = nil
end)

return Remotes
