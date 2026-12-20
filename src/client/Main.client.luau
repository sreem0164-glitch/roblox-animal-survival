-- 원숭이 보호구역 클라이언트 시작점
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Action = Remotes:WaitForChild("Action") :: RemoteEvent

local HUD = require(script.Parent.Controllers.HUD)
local Feedback = require(script.Parent.Controllers.Feedback)
local Input = require(script.Parent.Controllers.Input)
local GuardianIndicator = require(script.Parent.Controllers.GuardianIndicator)

local function banana()
	Action:FireServer("Banana")
end
local function recall()
	Action:FireServer("Recall")
end

HUD.build(banana, recall)
Feedback.init(HUD)
Input.init(banana, recall)
GuardianIndicator.init()

local NotifyEvent = Remotes:WaitForChild("Notify") :: RemoteEvent
local FloatEvent = Remotes:WaitForChild("Float") :: RemoteEvent
local FxEvent = Remotes:WaitForChild("Fx") :: RemoteEvent

NotifyEvent.OnClientEvent:Connect(function(text: string, kind: string)
	HUD.notify(text, kind)
end)
FloatEvent.OnClientEvent:Connect(function(pos: Vector3, text: string, color: Color3, size: number)
	Feedback.float(pos, text, color, size)
end)
FxEvent.OnClientEvent:Connect(function(kind: string, pos: Vector3, extra: any)
	Feedback.fx(kind, pos, extra)
end)
