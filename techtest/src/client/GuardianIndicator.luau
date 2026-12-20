-- 나를 쫓는 수호자의 방향·거리 표시 (평지 프로토타입에서 복사, 검색 위치만 WorldTree로 변경)
-- 화면 안에 있으면 수호자 위에, 화면 밖이면 화면 가장자리에 아이콘을 붙여 방향을 알려 준다.
-- 가까울수록 아이콘이 커지고 흔들린다.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local GuardianIndicator = {}

local ICON = { Toucan = "🦜", Crocodile = "🐊" }

local holder: Frame
local icon: TextLabel
local dist: TextLabel

local function findChaser(): Model?
	local map = Workspace:FindFirstChild("WorldTree")
	if not map then
		return nil
	end
	for _, d in map:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("State") ~= nil then
			local st = d:GetAttribute("State")
			if (st == "chase" or st == "wake" or st == "telegraph" or st == "recover") and d:GetAttribute("TargetId") == player.UserId then
				return d
			end
		end
	end
	return nil
end

function GuardianIndicator.init()
	-- HUD의 UIScale 영향을 받지 않도록 별도 ScreenGui (뷰포트 좌표와 일치)
	local gui = Instance.new("ScreenGui")
	gui.Name = "WT_GuardianIndicator"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")
	holder = Instance.new("Frame")
	holder.Name = "GuardianIndicator"
	holder.Size = UDim2.fromOffset(110, 110)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = gui

	icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromScale(1, 0.7)
	icon.BackgroundTransparency = 1
	icon.TextScaled = true
	icon.Font = Enum.Font.GothamBlack
	icon.Text = "❗"
	icon.Parent = holder

	dist = Instance.new("TextLabel")
	dist.Size = UDim2.fromScale(1, 0.3)
	dist.Position = UDim2.fromScale(0, 0.7)
	dist.BackgroundTransparency = 1
	dist.TextScaled = true
	dist.Font = Enum.Font.GothamBold
	dist.TextColor3 = Color3.fromRGB(255, 120, 100)
	dist.TextStrokeTransparency = 0.2
	dist.Parent = holder

	local chaser: Model? = nil
	local scanAcc = 1
	RunService.RenderStepped:Connect(function(dt)
		scanAcc += dt
		if scanAcc >= 0.25 then
			scanAcc = 0
			chaser = if player:GetAttribute("Carrying") then findChaser() else nil
		end
		local cam = Workspace.CurrentCamera
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not chaser or not chaser.Parent or not cam or not root then
			holder.Visible = false
			return
		end
		local gpos = chaser:GetPivot().Position
		local d = (Vector3.new(gpos.X, 0, gpos.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude
		icon.Text = ICON[chaser:GetAttribute("Kind") or ""] or "❗"
		dist.Text = ("%s %d"):format(chaser:GetAttribute("DisplayName") or "", math.floor(d))

		-- 가까울수록 크게 (60스터드 이내부터), 30스터드 안이면 흔들림
		local near = math.clamp(1 - d / 60, 0, 1)
		local size = 70 + 70 * near
		local shake = near > 0.5 and (math.sin(os.clock() * 40) * 6 * near) or 0
		holder.Size = UDim2.fromOffset(size, size)

		local vp = cam.ViewportSize
		local sp, onScreen = cam:WorldToViewportPoint(gpos)
		local x, y
		if onScreen then
			x, y = sp.X, sp.Y - size * 0.6
		else
			-- 화면 밖: 카메라 기준 방향을 화면 가장자리로 밀어낸다
			local rel = cam.CFrame:PointToObjectSpace(gpos)
			local dir = Vector2.new(rel.X, -rel.Y)
			if dir.Magnitude < 0.001 then
				dir = Vector2.new(0, 1)
			end
			if rel.Z > 0 then
				-- 뒤쪽: 아래 가장자리로
				dir = Vector2.new(dir.X, math.abs(dir.Y) + 0.5)
			end
			dir = dir.Unit
			local margin = size * 0.6
			local cx, cy = vp.X / 2, vp.Y / 2
			local k = math.min((cx - margin) / math.max(math.abs(dir.X), 1e-3), (cy - margin) / math.max(math.abs(dir.Y), 1e-3))
			x, y = cx + dir.X * k, cy + dir.Y * k
		end
		holder.Position = UDim2.fromOffset(x + shake, y)
		holder.Visible = true
	end)
end

return GuardianIndicator
