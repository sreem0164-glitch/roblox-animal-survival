-- 원격 이벤트와 시각 피드백 전송 도우미
-- Notify(text, kind)       : 화면 상단 알림. kind = "info" | "good" | "fail" | "warn"
-- Float(pos, text, color, size) : 월드 위치에 떠오르는 숫자/글자
-- Fx(kind, pos, extra)     : 파티클·카메라 연출. kind = "pickup" | "success" | "fail" | "wake" | "recall" | "banana" | "collect" | "facility"
-- Action(name, arg)        : 클라이언트 → 서버 요청 (바나나, 귀환 등)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Remotes = {}

local folder = Instance.new("Folder")
folder.Name = "Remotes"
folder.Parent = ReplicatedStorage

local function make(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = folder
	return r
end

Remotes.NotifyEvent = make("Notify")
Remotes.FloatEvent = make("Float")
Remotes.FxEvent = make("Fx")
Remotes.ActionEvent = make("Action")

function Remotes.notify(player: Player?, text: string, kind: string?)
	if player then
		Remotes.NotifyEvent:FireClient(player, text, kind or "info")
	else
		Remotes.NotifyEvent:FireAllClients(text, kind or "info")
	end
end

-- 모두에게 보이는 떠오르는 글자
function Remotes.float(pos: Vector3, text: string, color: Color3?, size: number?)
	Remotes.FloatEvent:FireAllClients(pos, text, color or Color3.new(1, 1, 1), size or 1)
end

function Remotes.floatTo(player: Player, pos: Vector3, text: string, color: Color3?, size: number?)
	Remotes.FloatEvent:FireClient(player, pos, text, color or Color3.new(1, 1, 1), size or 1)
end

function Remotes.fx(kind: string, pos: Vector3, extra: any?)
	Remotes.FxEvent:FireAllClients(kind, pos, extra)
end

function Remotes.fxTo(player: Player, kind: string, pos: Vector3, extra: any?)
	Remotes.FxEvent:FireClient(player, kind, pos, extra)
end

-- 액션 핸들러 등록
local handlers = {}
function Remotes.onAction(name: string, fn: (Player, any) -> ())
	handlers[name] = fn
end

Remotes.ActionEvent.OnServerEvent:Connect(function(player: Player, name: any, arg: any)
	if typeof(name) ~= "string" then
		return
	end
	local fn = handlers[name]
	if fn and player.Parent == Players then
		fn(player, arg)
	end
end)

return Remotes
