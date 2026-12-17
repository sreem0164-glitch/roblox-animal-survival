-- 기초 건축: 정해진 칸에만 벽을 세운다
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildConfig = require(ReplicatedStorage.Shared.Config.BuildConfig)
local Build = require(script.Parent.Parent.Util.Build)
local RateLimit = require(script.Parent.Parent.Util.RateLimit)
local InventoryService = require(script.Parent.InventoryService)
local NotifyService = require(script.Parent.NotifyService)

local BuildingService = {}

local SLOT_COLOR = Color3.fromRGB(120, 230, 120)
local WALL_COLOR = Color3.fromRGB(150, 105, 65)

local limiter = RateLimit.new(0.3)

local function makeSlot(parent: Instance, position: Vector3, size: Vector3, index: number)
	local wallCfg = BuildConfig.Wall

	local marker = Build.part({
		Name = "WallSlot" .. index,
		Size = Vector3.new(size.X, 0.2, size.Z),
		CFrame = CFrame.new(position + Vector3.new(0, 0.1, 0)),
		Color = SLOT_COLOR,
		Material = Enum.Material.Neon,
		Transparency = 0.6,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})

	local buildPrompt = Build.prompt(
		marker,
		"벽 세우기",
		("나무 %d개"):format(wallCfg.Cost),
		Enum.KeyCode.E,
		Enum.KeyCode.ButtonX,
		wallCfg.BuildHoldSeconds,
		12
	)

	local wall: BasePart? = nil

	local function removeWall(player: Player)
		if not wall then
			return
		end
		wall:Destroy()
		wall = nil
		marker.Transparency = 0.6
		buildPrompt.Enabled = true
		InventoryService.addWood(player, wallCfg.RefundOnRemove)
	end

	buildPrompt.Triggered:Connect(function(player: Player)
		if not limiter:allow(player) or not Build.aliveRoot(player) then
			return
		end
		if wall then
			return
		end
		if InventoryService.getWood(player) < wallCfg.Cost then
			NotifyService.player(player, ("나무가 부족하다 (필요: %d개)"):format(wallCfg.Cost), "warn")
			return
		end
		InventoryService.removeWood(player, wallCfg.Cost)

		local newWall = Build.part({
			Name = "Wall",
			Size = Vector3.new(size.X, wallCfg.Height, size.Z),
			CFrame = CFrame.new(position + Vector3.new(0, wallCfg.Height / 2, 0)),
			Color = WALL_COLOR,
			Material = Enum.Material.WoodPlanks,
			Parent = parent,
		})
		wall = newWall
		marker.Transparency = 1
		buildPrompt.Enabled = false

		local removePrompt = Build.prompt(
			newWall,
			"벽 철거",
			("나무 %d개 돌려받음"):format(wallCfg.RefundOnRemove),
			Enum.KeyCode.R,
			Enum.KeyCode.ButtonY,
			wallCfg.RemoveHoldSeconds,
			10
		)
		removePrompt.Triggered:Connect(function(remover: Player)
			if limiter:allow(remover) and Build.aliveRoot(remover) then
				removeWall(remover)
			end
		end)
	end)
end

function BuildingService.init(map)
	local cfg = BuildConfig
	local wallCfg = cfg.Wall
	local H = cfg.BaseHalfSize
	local W = wallCfg.Width
	local T = wallCfg.Thickness
	local n = cfg.SegmentsPerSide
	local center = map.baseCenter

	local folder = Instance.new("Folder")
	folder.Name = "BaseWalls"
	folder.Parent = map.buildings

	-- 변마다: 벽이 X축 방향(북·남)인지 Z축 방향(서·동)인지, 고정 좌표
	local sides = {
		{ name = "North", alongX = true, fixed = -H },
		{ name = "South", alongX = true, fixed = H },
		{ name = "West", alongX = false, fixed = -H },
		{ name = "East", alongX = false, fixed = H },
	}

	local index = 0
	for _, side in sides do
		for i = 1, n do
			local t = (i - (n + 1) / 2) * W
			local position, size
			if side.alongX then
				position = center + Vector3.new(t, 0, side.fixed)
				size = Vector3.new(W, 0, T)
			else
				position = center + Vector3.new(side.fixed, 0, t)
				size = Vector3.new(T, 0, W)
			end

			if side.name == cfg.GateSide and i == cfg.GateIndex then
				-- 입구: 벽을 세울 수 없는 칸. 양옆에 기둥만 세운다.
				local half = if side.alongX then Vector3.new(W / 2, 0, 0) else Vector3.new(0, 0, W / 2)
				for _, sign in { -1, 1 } do
					Build.part({
						Name = "GatePost",
						Size = Vector3.new(1, wallCfg.Height + 1, 1),
						CFrame = CFrame.new(position + half * sign + Vector3.new(0, (wallCfg.Height + 1) / 2, 0)),
						Color = WALL_COLOR,
						Material = Enum.Material.Wood,
						Parent = folder,
					})
				end
				local gateSign = Build.part({
					Name = "GateSign",
					Size = Vector3.new(1, 1, 1),
					CFrame = CFrame.new(position + Vector3.new(0, wallCfg.Height + 1, 0)),
					Transparency = 1,
					CanCollide = false,
					CanQuery = false,
					Parent = folder,
				})
				Build.label(gateSign, 0, 120, 30, 80).Text = "입구"
			else
				index += 1
				makeSlot(folder, position, size, index)
			end
		end
	end
end

return BuildingService
