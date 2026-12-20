-- 서식지 설정. 프로토타입 1은 숲과 늪 2곳. 모두 [테스트 가정].
-- Center는 맵 원점(광장 중심) 기준. 입구 = Center 방향 반대쪽 가장자리.
return {
	{
		Id = "Forest",
		Tier = 0,
		Name = "바나나 숲",
		Center = Vector3.new(0, 0, -470),
		Radius = 85,
		BaseIncome = 1,
		AgilityReq = 0,
		GroundColor = Color3.fromRGB(86, 140, 62),
		Trees = 26,
		SpawnPoints = 8,
		MaxActiveBase = 3, -- 동시 활성 = MaxActiveBase + ceil(인원 / 2)
		RespawnSeconds = 20,
		RespawnJitter = 10,
		DespawnSeconds = 180,
		Guardian = {
			Kind = "Toucan",
			Name = "큰부리새",
			Scale = 2.0, -- 서식지마다 다르게. 높은 단계일수록 크게 [가정]
			MouthOffset = 3.5, -- 잡기 판정 기준점: 몸 중심에서 정면으로 (Scale 1 기준 스터드)
			MinSpeed = 14,
			WakeSeconds = 0.9,
			GiveUpSeconds = 8,
			CatchRadius = 4.5,
			LeashExtra = 20, -- 서식지 반경 + 20 밖으로 나가면 포기
			FlyHeight = 5,
		},
		Patches = {},
	},
	{
		Id = "Swamp",
		Tier = 1,
		Name = "맹그로브 늪",
		Center = Vector3.new(400, 0, -330),
		Radius = 95,
		BaseIncome = 25,
		AgilityReq = 300,
		GroundColor = Color3.fromRGB(70, 92, 58),
		Trees = 18,
		SpawnPoints = 8,
		MaxActiveBase = 3,
		RespawnSeconds = 20,
		RespawnJitter = 10,
		DespawnSeconds = 180,
		Guardian = {
			Kind = "Crocodile",
			Name = "악어",
			Scale = 2.6,
			MouthOffset = 6,
			MinSpeed = 14,
			WakeSeconds = 0.9,
			GiveUpSeconds = 12,
			CatchRadius = 4.5,
			LeashExtra = 20,
			WaterSpeedMult = 1.25,
			MudSpeedMult = 0.7,
		},
		-- 물(Water) / 진흙(Mud) 구역. 오프셋은 서식지 중심 기준 (x, z, 반경)
		Patches = {
			{ Kind = "Water", X = -30, Z = 10, R = 26 },
			{ Kind = "Water", X = 35, Z = -25, R = 22 },
			{ Kind = "Water", X = 10, Z = 45, R = 18 },
			{ Kind = "Mud", X = -45, Z = -35, R = 20 },
			{ Kind = "Mud", X = 45, Z = 30, R = 18 },
			{ Kind = "Mud", X = -10, Z = -55, R = 16 },
		},
	},
}
