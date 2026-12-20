-- 서버 → 클라이언트 알림 (화면 위 배너)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NotifyService = {}

local remote: RemoteEvent

function NotifyService.init()
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	local existing = folder:FindFirstChild("Notify")
	if existing and existing:IsA("RemoteEvent") then
		remote = existing
	else
		remote = Instance.new("RemoteEvent")
		remote.Name = "Notify"
		remote.Parent = folder
	end
end

-- kind: "info" | "warn" | "danger" | "good"
function NotifyService.all(text: string, kind: string?)
	remote:FireAllClients(text, kind or "info")
end

function NotifyService.player(player: Player, text: string, kind: string?)
	remote:FireClient(player, text, kind or "info")
end

return NotifyService
