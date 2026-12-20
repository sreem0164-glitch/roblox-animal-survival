-- 원숭이 설정. 모두 [테스트 가정].
return {
	-- 등급: 확률, 수익 배율, 표시 색
	-- SizeMult: 좋은 등급일수록 몸이 커진다 (화면 크기 배율에 곱함)
	Rarities = {
		{ Name = "일반", Chance = 0.60, Mult = 1, SizeMult = 1.0, Color = Color3.fromRGB(235, 235, 235) },
		{ Name = "희귀", Chance = 0.25, Mult = 3, SizeMult = 1.1, Color = Color3.fromRGB(90, 170, 255) },
		{ Name = "에픽", Chance = 0.10, Mult = 8, SizeMult = 1.25, Color = Color3.fromRGB(190, 110, 255) },
		{ Name = "전설", Chance = 0.045, Mult = 25, SizeMult = 1.45, Color = Color3.fromRGB(255, 200, 60) },
		{ Name = "신화", Chance = 0.005, Mult = 80, SizeMult = 1.7, Color = Color3.fromRGB(255, 90, 120) },
	},

	-- 크기: 로그정규 (중앙값 1, σ 0.99), 범위 0.5 ~ 30
	WeightSigma = 0.99,
	WeightMin = 0.5,
	WeightMax = 30,
	-- 화면 크기 배율 = clamp(크기^(1/3), ScaleMin, ScaleMax)
	ScaleMin = 0.75,
	ScaleMax = 1.9,

	-- 돌연변이 (0 = 없음)
	Mutations = {
		{ Name = "반짝", Chance = 0.05, Mult = 1.5, Color = nil, Sparkle = true },
		{ Name = "황금", Chance = 0.015, Mult = 2, Color = Color3.fromRGB(255, 196, 40) },
		{ Name = "그림자", Chance = 0.005, Mult = 3, Color = Color3.fromRGB(45, 40, 60) },
		{ Name = "무지개", Chance = 0.001, Mult = 5, Color = Color3.fromRGB(255, 80, 200) },
	},

	-- 서식지별 종 (몸 색, 얼굴 색, 기본 무게 kg)
	Species = {
		Forest = {
			{ Name = "바나나원숭이", Body = Color3.fromRGB(122, 78, 44), Face = Color3.fromRGB(232, 196, 150), BaseKg = 6 },
			{ Name = "꼬마 마카크", Body = Color3.fromRGB(160, 120, 80), Face = Color3.fromRGB(240, 170, 160), BaseKg = 4 },
		},
		Swamp = {
			{ Name = "늪 긴코원숭이", Body = Color3.fromRGB(196, 110, 50), Face = Color3.fromRGB(245, 200, 160), BaseKg = 12 },
			{ Name = "맹그로브 거미원숭이", Body = Color3.fromRGB(50, 45, 40), Face = Color3.fromRGB(200, 160, 130), BaseKg = 8 },
		},
	},

	-- 성격: 뽑힐 비중, 발버둥 증가/초, 특수 규칙
	Personalities = {
		Calm = { Name = "얌전이", Weight = 4, StrugglePerSec = 0.035 },
		Timid = { Name = "겁쟁이", Weight = 3, StrugglePerSec = 0.045, NearGuardianMult = 2.5, NearGuardianRadius = 25 },
		Glutton = { Name = "먹보", Weight = 3, StrugglePerSec = 0.06, BananaResets = true },
	},
	BananaCalm = 0.45, -- 바나나 1개당 발버둥 감소

	PickupHoldSeconds = 0.6,
	PickupDistance = 9,
	PickupTweenSeconds = 0.35,

	-- 기지 안 자유 이동
	Roam = {
		Speed = 5,
		PauseMin = 1.5,
		PauseMax = 4,
		TickSeconds = 0.1,
	},
}
