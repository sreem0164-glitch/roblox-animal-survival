-- 경제 수치. tools/econ_sim.py 와 같은 이름·값을 쓴다. 모두 [테스트 가정].
return {
	-- 기지 구역 [확정]
	PlaySlots = 8,
	ProtectSlots = 2,
	ProtectRate = 0.7,
	StorageSlots = 20,

	-- 수익: 서식지 기본값 B = BiomeConfig.BaseIncome, 리버스 배율 1 + 0.5R
	RebirthIncome = 0.5,
	IncomeTickSeconds = 1,

	-- 이동속도: S(A) = min(SpeedMax, SpeedBase + SpeedPerLog × log10(1 + A))
	SpeedBase = 16,
	SpeedPerLog = 5.5,
	SpeedMax = 92, -- 모바일 조작성 테스트 대상 (70~92)
	GuardianSpeedFactor = 0.97, -- 수호자 = 0.97 × S(서식지 민첩 조건)

	-- 러닝머신
	TrainGain0 = 4, -- 민첩/초 = TrainGain0 × TrainGrowth^L × (1 + RebirthTrain × R)
	TrainGrowth = 1.32,
	TrainCost0 = 15, -- 강화 비용 = TrainCost0 × TrainCostGrowth^L
	TrainCostGrowth = 1.45,
	TrainLevelPerTier = 5, -- 레벨 상한 = 5 × (시설 단계 + 1) + floor(0.5 × R)
	TrainLevelPerRebirth = 0.5,
	RebirthTrain = 0.3,
	TrainTickSeconds = 0.5,

	-- 서식지 시설: 비용 = FacilityK × B_b × (1 + 0.5R)^FacilityExp
	FacilityK = 1500,
	FacilityExp = 1.75,
	-- 시설 없는 서식지 원숭이: "cap" = 지은 최고 시설 단계 수준으로만 번다 (채택)
	FacilityMode = "cap",
	FreeSwampFacilityOnFirstSwampMonkey = true, -- [확정] 튜토리얼 보상

	-- 속도 경험치 (러닝머신 외). 값은 "러닝머신 n초분"
	XpCarrySeconds = 2, -- × (서식지 단계 + 1)
	XpEscapeSeconds = 1,
	XpNewBiomeSeconds = 20,

	-- 바나나 (판매 금지 [확정])
	BananaStart = 3,
	BananaMax = 5,
	BananaCooldown = 1.0,
}
