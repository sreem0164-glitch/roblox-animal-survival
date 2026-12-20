-- 파트·프롬프트·라벨을 만드는 공통 함수 (생존 게임 Build.luau에서 가져와 확장)
local Build = {}

export type PartProps = {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3?,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	CanCollide: boolean?,
	CanQuery: boolean?,
	CanTouch: boolean?,
	Anchored: boolean?,
	Parent: Instance?,
}

function Build.part(props: PartProps): Part
	local p = Instance.new("Part")
	p.Name = props.Name or "Part"
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color or Color3.fromRGB(163, 162, 165)
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0
	p.Anchored = if props.Anchored == nil then true else props.Anchored
	p.CanCollide = if props.CanCollide == nil then true else props.CanCollide
	p.CanQuery = if props.CanQuery == nil then true else props.CanQuery
	p.CanTouch = if props.CanTouch == nil then false else props.CanTouch
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.Parent
	return p
end

-- 바닥에 까는 원판 (원통을 눕힌다). y는 윗면 높이.
function Build.disk(name: string, center: Vector3, radius: number, y: number, color: Color3, material: Enum.Material?, parent: Instance): Part
	return Build.part({
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, radius * 2, radius * 2),
		CFrame = CFrame.new(center.X, y - 0.5, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material or Enum.Material.Grass,
		Parent = parent,
	})
end

function Build.prompt(
	parent: Instance,
	action: string,
	objectText: string,
	hold: number?,
	distance: number?,
	keyboard: Enum.KeyCode?
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = keyboard or Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = hold or 0
	prompt.MaxActivationDistance = distance or 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

-- 파트 위에 떠 있는 글자. TextLabel을 돌려준다.
function Build.label(adornee: BasePart, offsetY: number, width: number, height: number, maxDistance: number?): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(width, height)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = maxDistance or 100
	gui.Adornee = adornee
	gui.Parent = adornee

	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.RichText = true
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.3
	text.Text = ""
	text.Parent = gui
	return text
end

-- 표지판 (나무 기둥 + 판 + 글자)
function Build.sign(cf: CFrame, text: string, parent: Instance, width: number?)
	local w = width or 14
	Build.part({ Name = "SignPost", Size = Vector3.new(0.6, 6, 0.6), CFrame = cf * CFrame.new(0, 3, 0), Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood, Parent = parent })
	local board = Build.part({ Name = "SignBoard", Size = Vector3.new(w, 3, 0.4), CFrame = cf * CFrame.new(0, 6.5, 0), Color = Color3.fromRGB(150, 105, 60), Material = Enum.Material.WoodPlanks, Parent = parent })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(w * 40, 120)
	gui.Parent = board
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = Color3.fromRGB(255, 245, 220)
	t.Text = text
	t.Parent = gui
	local front = gui:Clone()
	front.Face = Enum.NormalId.Front
	front.Parent = board
	return board
end

-- 플레이어 캐릭터가 살아 있으면 HumanoidRootPart, Humanoid를 돌려준다
function Build.aliveRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root, humanoid
	end
	return nil, nil
end

function Build.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

return Build
