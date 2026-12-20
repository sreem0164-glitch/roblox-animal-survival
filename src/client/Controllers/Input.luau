-- 키보드 단축키: Q = 바나나, R = 귀환. 모바일은 HUD 버튼을 쓴다.
local ContextActionService = game:GetService("ContextActionService")

local Input = {}

function Input.init(onBanana: () -> (), onRecall: () -> ())
	ContextActionService:BindAction("SAM_Banana", function(_, state)
		if state == Enum.UserInputState.Begin then
			onBanana()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)
	ContextActionService:BindAction("SAM_Recall", function(_, state)
		if state == Enum.UserInputState.Begin then
			onRecall()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.R, Enum.KeyCode.ButtonB)
end

return Input
