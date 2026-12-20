-- 임시 원숭이 모델 (기본 Part로 조립). 정면은 -Z 방향.
-- 모든 파트는 Anchored + 충돌 없음. 이동은 MonkeyAI가 Model:PivotTo로 한다.
local Debris = game:GetService("Debris")

local Build = require(script.Parent.Parent.Util.Build)

local MonkeyModel = {}

MonkeyModel.ROOT_HEIGHT = 1.6 -- 발바닥에서 몸통 중심까지

local BROWN = Color3.fromRGB(122, 78, 44)
local TAN = Color3.fromRGB(232, 196, 150)
local BLACK = Color3.fromRGB(20, 20, 20)
local SACK = Color3.fromRGB(196, 160, 110)

local POSES = {
	Rest = {
		LeftArm = CFrame.new(-1.15, 0, -0.2),
		RightArm = CFrame.new(1.15, 0, -0.2),
	},
	Clap = {
		LeftArm = CFrame.new(-0.3, 0.7, -1.0) * CFrame.Angles(math.rad(80), 0, 0),
		RightArm = CFrame.new(0.3, 0.7, -1.0) * CFrame.Angles(math.rad(80), 0, 0),
	},
	Carry = {
		LeftArm = CFrame.new(-0.7, 0.4, -1.0) * CFrame.Angles(math.rad(70), 0, 0),
		RightArm = CFrame.new(0.7, 0.4, -1.0) * CFrame.Angles(math.rad(70), 0, 0),
	},
	Climb = {
		LeftArm = CFrame.new(-0.8, 1.2, -0.6) * CFrame.Angles(math.rad(-20), 0, 0),
		RightArm = CFrame.new(0.8, 1.2, -0.6) * CFrame.Angles(math.rad(-20), 0, 0),
	},
}

local function piece(model: Model, root: BasePart, name: string, shape: Enum.PartType, size: Vector3, color: Color3, offset: CFrame): Part
	return Build.part({
		Name = name,
		Shape = shape,
		Size = size,
		CFrame = root.CFrame * offset,
		Color = color,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
end

function MonkeyModel.build(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Monkey"

	local root = Build.part({
		Name = "Root",
		Size = Vector3.one,
		CFrame = CFrame.new(0, MonkeyModel.ROOT_HEIGHT, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
	model.PrimaryPart = root

	local Ball = Enum.PartType.Ball
	local Block = Enum.PartType.Block
	local parts: { [string]: any } = { Root = root }

	parts.Body = piece(model, root, "Body", Ball, Vector3.one * 2.2, BROWN, CFrame.new(0, 0, 0))
	parts.Belly = piece(model, root, "Belly", Ball, Vector3.one * 1.5, TAN, CFrame.new(0, -0.1, -0.5))
	parts.Head = piece(model, root, "Head", Ball, Vector3.one * 1.7, BROWN, CFrame.new(0, 1.45, -0.2))
	parts.Face = piece(model, root, "Face", Ball, Vector3.one * 1.15, TAN, CFrame.new(0, 1.35, -0.75))
	piece(model, root, "LeftEar", Ball, Vector3.one * 0.7, TAN, CFrame.new(-0.9, 1.6, -0.2))
	piece(model, root, "RightEar", Ball, Vector3.one * 0.7, TAN, CFrame.new(0.9, 1.6, -0.2))
	piece(model, root, "LeftEye", Ball, Vector3.one * 0.28, BLACK, CFrame.new(-0.25, 1.6, -1.25))
	piece(model, root, "RightEye", Ball, Vector3.one * 0.28, BLACK, CFrame.new(0.25, 1.6, -1.25))
	parts.LeftArm = piece(model, root, "LeftArm", Block, Vector3.new(0.45, 1.5, 0.45), BROWN, POSES.Rest.LeftArm)
	parts.RightArm = piece(model, root, "RightArm", Block, Vector3.new(0.45, 1.5, 0.45), BROWN, POSES.Rest.RightArm)
	piece(model, root, "LeftLeg", Block, Vector3.new(0.55, 1.0, 0.55), BROWN, CFrame.new(-0.5, -1.1, 0))
	piece(model, root, "RightLeg", Block, Vector3.new(0.55, 1.0, 0.55), BROWN, CFrame.new(0.5, -1.1, 0))
	piece(model, root, "Tail", Block, Vector3.new(0.25, 0.25, 2.0), BROWN, CFrame.new(0, -0.2, 1.5) * CFrame.Angles(math.rad(30), 0, 0))

	parts.Label = Build.label(root, 3.4, 180, 40, 150)

	model.Parent = parent
	return model, parts
end

function MonkeyModel.setPose(parts, poseName: string)
	local pose = POSES[poseName]
	if not pose then
		return
	end
	local rootCF = parts.Root.CFrame
	for name, offset in pose do
		parts[name].CFrame = rootCF * offset
	end
	parts.CurrentPose = poseName
end

function MonkeyModel.setLabel(parts, text: string)
	parts.Label.Text = text
end

-- 자루를 손에 든다 / 내려놓는다
function MonkeyModel.setCarry(model: Model, parts, carrying: boolean)
	if carrying and not parts.Bag then
		parts.Bag = Build.part({
			Name = "Bag",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1.6,
			CFrame = parts.Root.CFrame * CFrame.new(0, 0.5, -1.5),
			Color = SACK,
			Material = Enum.Material.Fabric,
			CanCollide = false,
			CanQuery = false,
			Parent = model,
		})
		MonkeyModel.setPose(parts, "Carry")
	elseif not carrying and parts.Bag then
		parts.Bag:Destroy()
		parts.Bag = nil
		MonkeyModel.setPose(parts, "Rest")
	end
end

function MonkeyModel.playSound(parts, soundId: string)
	if soundId == nil or soundId == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://" .. soundId
	sound.RollOffMaxDistance = 150
	sound.Parent = parts.Root
	sound:Play()
	Debris:AddItem(sound, 5)
end

-- 박수 한 번: 팔을 모았다가 0.15초 뒤 원래대로
function MonkeyModel.clap(parts, soundId: string)
	MonkeyModel.setPose(parts, "Clap")
	MonkeyModel.playSound(parts, soundId)
	task.delay(0.15, function()
		if parts.Root.Parent and parts.CurrentPose == "Clap" then
			MonkeyModel.setPose(parts, if parts.Bag then "Carry" else "Rest")
		end
	end)
end

return MonkeyModel
