-- 수호자 모델 (기본 Part 조립). Root만 Anchored, 나머지는 Weld. 정면 = -Z.
local Build = require(script.Parent.Parent.Util.Build)

local GuardianModel = {}

-- 조립 중인 모델의 크기 배율 (build 안에서만 바뀐다)
local S = 1

local function sc(offset: CFrame): CFrame
	return CFrame.new(offset.Position * S) * offset.Rotation
end

local function make(model: Model, root: BasePart, welds, name: string, shape: Enum.PartType, size: Vector3, color: Color3, offset: CFrame, material: Enum.Material?)
	local p = Build.part({
		Name = name,
		Shape = shape,
		Size = size * S,
		CFrame = root.CFrame * sc(offset),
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
	w.C0 = sc(offset)
	w.Parent = p
	welds[name] = { Weld = w, Base = sc(offset) }
	return p
end

local function toucan(model, root, welds)
	local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
	local black = Color3.fromRGB(25, 25, 30)
	make(model, root, welds, "Body", Ball, Vector3.new(2.6, 2.6, 3.4), black, CFrame.new(0, 0, 0))
	make(model, root, welds, "Chest", Ball, Vector3.new(1.8, 1.8, 1.2), Color3.fromRGB(255, 240, 200), CFrame.new(0, 0.3, -1.3))
	make(model, root, welds, "Head", Ball, Vector3.one * 1.9, black, CFrame.new(0, 1.5, -1.2))
	make(model, root, welds, "Beak", Block, Vector3.new(0.8, 0.9, 2.6), Color3.fromRGB(255, 140, 30), CFrame.new(0, 1.4, -3.1))
	make(model, root, welds, "BeakTip", Block, Vector3.new(0.6, 0.6, 0.6), Color3.fromRGB(220, 40, 40), CFrame.new(0, 1.35, -4.5))
	make(model, root, welds, "LeftEye", Ball, Vector3.one * 0.45, Color3.fromRGB(80, 200, 255), CFrame.new(-0.55, 1.8, -1.9), Enum.Material.Neon)
	make(model, root, welds, "RightEye", Ball, Vector3.one * 0.45, Color3.fromRGB(80, 200, 255), CFrame.new(0.55, 1.8, -1.9), Enum.Material.Neon)
	make(model, root, welds, "LeftWing", Block, Vector3.new(3.2, 0.3, 2.2), black, CFrame.new(-2.2, 0.4, 0.2))
	make(model, root, welds, "RightWing", Block, Vector3.new(3.2, 0.3, 2.2), black, CFrame.new(2.2, 0.4, 0.2))
	make(model, root, welds, "Tail", Block, Vector3.new(1.0, 0.3, 2.0), black, CFrame.new(0, 0, 2.4))
end

local function crocodile(model, root, welds)
	local Block, Ball = Enum.PartType.Block, Enum.PartType.Ball
	local green = Color3.fromRGB(70, 110, 50)
	make(model, root, welds, "Body", Block, Vector3.new(3.4, 1.8, 6), green, CFrame.new(0, 0, 0), Enum.Material.Slate)
	make(model, root, welds, "Head", Block, Vector3.new(2.6, 1.4, 2.6), green, CFrame.new(0, 0.1, -4.2), Enum.Material.Slate)
	make(model, root, welds, "Jaw", Block, Vector3.new(2.2, 0.6, 3.0), Color3.fromRGB(200, 190, 140), CFrame.new(0, -0.4, -6.3))
	make(model, root, welds, "Snout", Block, Vector3.new(2.2, 0.7, 3.0), green, CFrame.new(0, 0.35, -6.3), Enum.Material.Slate)
	make(model, root, welds, "LeftEye", Ball, Vector3.one * 0.6, Color3.fromRGB(255, 220, 60), CFrame.new(-0.8, 1.0, -4.4), Enum.Material.Neon)
	make(model, root, welds, "RightEye", Ball, Vector3.one * 0.6, Color3.fromRGB(255, 220, 60), CFrame.new(0.8, 1.0, -4.4), Enum.Material.Neon)
	make(model, root, welds, "Tail1", Block, Vector3.new(2.4, 1.2, 3.5), green, CFrame.new(0, -0.1, 4.6), Enum.Material.Slate)
	make(model, root, welds, "Tail2", Block, Vector3.new(1.4, 0.8, 3.5), green, CFrame.new(0, -0.2, 7.8), Enum.Material.Slate)
	for i, x in { -1.9, 1.9 } do
		make(model, root, welds, "LegF" .. i, Block, Vector3.new(0.8, 1.0, 0.8), green, CFrame.new(x, -1.1, -1.8))
		make(model, root, welds, "LegB" .. i, Block, Vector3.new(0.8, 1.0, 0.8), green, CFrame.new(x, -1.1, 1.8))
	end
end

-- kind: "Toucan" | "Crocodile"
function GuardianModel.build(parent: Instance, kind: string, name: string, scale: number?)
	S = scale or 1
	local model = Instance.new("Model")
	model.Name = "Guardian_" .. kind
	local root = Build.part({
		Name = "Root",
		Size = Vector3.one,
		CFrame = CFrame.new(),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
	model.PrimaryPart = root
	local welds = {}
	if kind == "Toucan" then
		toucan(model, root, welds)
	else
		crocodile(model, root, welds)
	end
	local label = Build.label(root, 3 + 3 * S, 200, 50, 200)
	local status = Build.label(root, 5 + 4 * S, 90, 70, 200)
	status.Name = "Status"
	status.TextColor3 = Color3.fromRGB(255, 220, 80)
	model.Parent = parent
	return model, { Root = root, Welds = welds, Label = label, Status = status, Kind = kind, Name = name, Scale = S }
end

-- 날개짓/입 벌림 같은 간단한 움직임. t = 시간, intensity 0~1
function GuardianModel.animate(parts, t: number, intensity: number)
	local w = parts.Welds
	if parts.Kind == "Toucan" then
		local flap = math.sin(t * (8 + 10 * intensity)) * (0.2 + 0.6 * intensity)
		if w.LeftWing then
			w.LeftWing.Weld.C0 = w.LeftWing.Base * CFrame.Angles(0, 0, flap)
			w.RightWing.Weld.C0 = w.RightWing.Base * CFrame.Angles(0, 0, -flap)
		end
	else
		local jaw = math.max(0, math.sin(t * (4 + 8 * intensity))) * 0.5 * intensity
		if w.Snout then
			w.Snout.Weld.C0 = w.Snout.Base * CFrame.new(0, 0.6 * parts.Scale, 1.5 * parts.Scale) * CFrame.Angles(jaw, 0, 0) * CFrame.new(0, -0.6 * parts.Scale, -1.5 * parts.Scale)
		end
		local sway = math.sin(t * (3 + 6 * intensity)) * (0.1 + 0.3 * intensity)
		if w.Tail2 then
			w.Tail2.Weld.C0 = w.Tail2.Base * CFrame.Angles(0, sway, 0)
		end
	end
end

-- 자는 자세(엎드림) ↔ 일어선 자세
function GuardianModel.setSleeping(parts, sleeping: boolean)
	local head = parts.Welds.Head
	if head then
		head.Weld.C0 = if sleeping then head.Base * CFrame.new(0, -0.6 * parts.Scale, 0) * CFrame.Angles(math.rad(25), 0, 0) else head.Base
	end
end

return GuardianModel
