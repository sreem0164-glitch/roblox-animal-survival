-- 원숭이 모델 (기본 Part 조립, 생존 게임 모델을 개선). 정면 = -Z.
-- 구조: Root(투명) 하나만 Anchored. 나머지 파트는 Weld(C0 = 자세 오프셋)로 Root에 붙는다.
--  - 땅에 있을 때: Root Anchored → PivotTo로 이동
--  - 운반할 때: Root Anchored 해제 → 캐릭터 HumanoidRootPart에 Weld
--  - 자세 변경: 팔/다리 Weld의 C0만 바꾼다 (어느 상태에서나 동작)
local MonkeyConfig = require(game:GetService("ReplicatedStorage").WTShared.MonkeyConfig)
local Build = require(script.Parent.Parent.Util.Build)

local MonkeyModel = {}

MonkeyModel.ROOT_HEIGHT = 1.6 -- 크기 1일 때 발바닥 → 몸통 중심

local BLACK = Color3.fromRGB(20, 20, 20)

-- 자세별 팔·다리 오프셋 (크기 1 기준)
local POSES = {
	Rest = {
		LeftArm = CFrame.new(-1.15, 0, -0.2),
		RightArm = CFrame.new(1.15, 0, -0.2),
		LeftLeg = CFrame.new(-0.5, -1.1, 0),
		RightLeg = CFrame.new(0.5, -1.1, 0),
	},
	Sit = {
		LeftArm = CFrame.new(-0.9, -0.2, -0.6) * CFrame.Angles(math.rad(40), 0, 0),
		RightArm = CFrame.new(0.9, -0.2, -0.6) * CFrame.Angles(math.rad(40), 0, 0),
		LeftLeg = CFrame.new(-0.55, -0.9, -0.6) * CFrame.Angles(math.rad(80), 0, 0),
		RightLeg = CFrame.new(0.55, -0.9, -0.6) * CFrame.Angles(math.rad(80), 0, 0),
	},
	Scratch = {
		LeftArm = CFrame.new(-1.15, 0, -0.2),
		RightArm = CFrame.new(0.8, 1.6, -0.1) * CFrame.Angles(0, 0, math.rad(150)),
		LeftLeg = CFrame.new(-0.5, -1.1, 0),
		RightLeg = CFrame.new(0.5, -1.1, 0),
	},
	Cheer = {
		LeftArm = CFrame.new(-1.0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(-160)),
		RightArm = CFrame.new(1.0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(160)),
		LeftLeg = CFrame.new(-0.5, -1.1, 0),
		RightLeg = CFrame.new(0.5, -1.1, 0),
	},
	-- 발버둥 A/B를 번갈아 쓴다
	FlailA = {
		LeftArm = CFrame.new(-1.1, 1.0, 0) * CFrame.Angles(0, 0, math.rad(-130)),
		RightArm = CFrame.new(1.2, -0.2, -0.3) * CFrame.Angles(math.rad(-30), 0, math.rad(40)),
		LeftLeg = CFrame.new(-0.6, -1.0, 0.3) * CFrame.Angles(math.rad(-40), 0, 0),
		RightLeg = CFrame.new(0.6, -1.0, -0.3) * CFrame.Angles(math.rad(40), 0, 0),
	},
	FlailB = {
		LeftArm = CFrame.new(-1.2, -0.2, -0.3) * CFrame.Angles(math.rad(-30), 0, math.rad(-40)),
		RightArm = CFrame.new(1.1, 1.0, 0) * CFrame.Angles(0, 0, math.rad(130)),
		LeftLeg = CFrame.new(-0.6, -1.0, -0.3) * CFrame.Angles(math.rad(40), 0, 0),
		RightLeg = CFrame.new(0.6, -1.0, 0.3) * CFrame.Angles(math.rad(-40), 0, 0),
	},
	-- 바나나 먹기 (두 손을 입으로)
	Eat = {
		LeftArm = CFrame.new(-0.35, 0.8, -1.0) * CFrame.Angles(math.rad(80), 0, math.rad(20)),
		RightArm = CFrame.new(0.35, 0.8, -1.0) * CFrame.Angles(math.rad(80), 0, math.rad(-20)),
		LeftLeg = CFrame.new(-0.5, -1.1, 0),
		RightLeg = CFrame.new(0.5, -1.1, 0),
	},
}
MonkeyModel.POSES = POSES

local function scaled(cf: CFrame, s: number): CFrame
	return CFrame.new(cf.Position * s) * cf.Rotation
end

-- species: MonkeyConfig.Species의 항목, opts = { scale, rarityColor, mutation }
function MonkeyModel.build(parent: Instance, species, opts)
	local s = opts.scale or 1
	local bodyColor = species.Body
	local mutation = opts.mutation and MonkeyConfig.Mutations[opts.mutation]
	if mutation and mutation.Color then
		bodyColor = mutation.Color
	end

	local model = Instance.new("Model")
	model.Name = "Monkey"

	local root = Build.part({
		Name = "Root",
		Size = Vector3.one * s,
		CFrame = CFrame.new(0, MonkeyModel.ROOT_HEIGHT * s, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
	model.PrimaryPart = root

	local welds = {}
	local function piece(name: string, shape: Enum.PartType, size: Vector3, color: Color3, offset: CFrame, material: Enum.Material?)
		local p = Build.part({
			Name = name,
			Shape = shape,
			Size = size * s,
			CFrame = root.CFrame * scaled(offset, s),
			Color = color,
			Material = material,
			CanCollide = false,
			CanQuery = false,
			Anchored = false,
			Parent = model,
		})
		p.Massless = true
		local w = Instance.new("Weld")
		w.Part0 = root
		w.Part1 = p
		w.C0 = scaled(offset, s)
		w.Parent = p
		welds[name] = w
		return p
	end

	local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
	local metal = if mutation and mutation.Name == "황금" then Enum.Material.Metal else nil
	piece("Body", Ball, Vector3.one * 2.2, bodyColor, CFrame.new(0, 0, 0), metal)
	piece("Belly", Ball, Vector3.one * 1.5, species.Face, CFrame.new(0, -0.1, -0.5))
	piece("Head", Ball, Vector3.one * 1.7, bodyColor, CFrame.new(0, 1.45, -0.2), metal)
	piece("Face", Ball, Vector3.one * 1.15, species.Face, CFrame.new(0, 1.35, -0.75))
	piece("LeftEar", Ball, Vector3.one * 0.7, species.Face, CFrame.new(-0.9, 1.6, -0.2))
	piece("RightEar", Ball, Vector3.one * 0.7, species.Face, CFrame.new(0.9, 1.6, -0.2))
	piece("LeftEye", Ball, Vector3.one * 0.28, BLACK, CFrame.new(-0.25, 1.6, -1.25))
	piece("RightEye", Ball, Vector3.one * 0.28, BLACK, CFrame.new(0.25, 1.6, -1.25))
	piece("LeftArm", Block, Vector3.new(0.45, 1.5, 0.45), bodyColor, POSES.Rest.LeftArm, metal)
	piece("RightArm", Block, Vector3.new(0.45, 1.5, 0.45), bodyColor, POSES.Rest.RightArm, metal)
	piece("LeftLeg", Block, Vector3.new(0.55, 1.0, 0.55), bodyColor, POSES.Rest.LeftLeg, metal)
	piece("RightLeg", Block, Vector3.new(0.55, 1.0, 0.55), bodyColor, POSES.Rest.RightLeg, metal)
	piece("Tail", Block, Vector3.new(0.25, 0.25, 2.0), bodyColor, CFrame.new(0, -0.2, 1.5) * CFrame.Angles(math.rad(30), 0, 0))
	-- 마스코트 새싹 (콘셉트 이미지 기준: 머리 위 초록 잎 2장)
	local leaf = Color3.fromRGB(110, 220, 90)
	piece("SproutStem", Block, Vector3.new(0.15, 0.5, 0.15), leaf, CFrame.new(0, 2.45, -0.2))
	piece("SproutL", Block, Vector3.new(0.6, 0.12, 0.35), leaf, CFrame.new(-0.3, 2.75, -0.2) * CFrame.Angles(0, 0, math.rad(25)))
	piece("SproutR", Block, Vector3.new(0.6, 0.12, 0.35), leaf, CFrame.new(0.3, 2.75, -0.2) * CFrame.Angles(0, 0, math.rad(-25)))

	-- 등급 표시: 에픽 이상은 은은한 빛
	if opts.rarity and opts.rarity >= 3 then
		local light = Instance.new("PointLight")
		light.Color = opts.rarityColor or Color3.new(1, 1, 1)
		light.Range = 8 + opts.rarity * 2
		light.Brightness = 1.5
		light.Parent = root
	end
	if mutation and mutation.Sparkle then
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = Color3.fromRGB(255, 255, 200)
		sp.Parent = model:FindFirstChild("Body")
	end

	local label = Build.label(root, 3.6 * s + 0.8, 220, 46, 120)

	model.Parent = parent
	return model, {
		Root = root,
		Welds = welds,
		Label = label,
		Scale = s,
		Pose = "Rest",
	}
end

function MonkeyModel.setPose(parts, poseName: string)
	local pose = POSES[poseName]
	if not pose or parts.Pose == poseName then
		return
	end
	parts.Pose = poseName
	for name, offset in pose do
		local w = parts.Welds[name]
		if w then
			w.C0 = scaled(offset, parts.Scale)
		end
	end
end

function MonkeyModel.setLabel(parts, text: string)
	parts.Label.Text = text
end

-- 땅에 놓인 상태로 (위치 = 발바닥 위치)
function MonkeyModel.placeAt(model: Model, parts, feet: Vector3, lookDir: Vector3?)
	parts.Root.Anchored = true
	local pos = feet + Vector3.new(0, MonkeyModel.ROOT_HEIGHT * parts.Scale, 0)
	local dir = lookDir or Vector3.new(0, 0, -1)
	if dir.Magnitude < 0.01 then
		dir = Vector3.new(0, 0, -1)
	end
	model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(dir.X, 0, dir.Z)))
end

-- 캐릭터 머리 위에 태운다 (운반 모션). 돌려주는 Weld의 C0를 흔들어 발버둥을 표현한다.
function MonkeyModel.attachToCharacter(model: Model, parts, hrp: BasePart): Weld
	local weld = Instance.new("Weld")
	weld.Name = "CarryWeld"
	weld.Part0 = hrp
	weld.Part1 = parts.Root
	weld.C0 = MonkeyModel.carryOffset(parts.Scale)
	parts.Root.Anchored = false
	parts.Root.Massless = true
	weld.Parent = parts.Root
	return weld
end

function MonkeyModel.carryOffset(scale: number): CFrame
	-- 머리 위에 엎드려 매달린 모습: 살짝 앞으로 기울임
	return CFrame.new(0, 3.2 + 1.2 * scale, 0.2) * CFrame.Angles(math.rad(-15), 0, 0)
end

function MonkeyModel.detach(parts)
	local w = parts.Root:FindFirstChild("CarryWeld")
	if w then
		w:Destroy()
	end
	parts.Root.Anchored = true
end

return MonkeyModel
