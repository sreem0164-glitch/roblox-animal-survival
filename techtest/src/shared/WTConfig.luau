-- 세계수 기술 시험 설정. 모든 수치는 [시험값]이며 여기서만 바꾼다.
-- 평지 프로토타입(src/)과 완전히 분리되어 있다. 저장(DataStore)은 쓰지 않는다.
return {
	Title = "원숭이 보호구역 · 세계수 기술 시험",

	-- 섬
	IslandRadius = 480,
	OceanSize = 3000,

	-- 세계수 (회색 시험판: 원기둥 굵기 고정, 경사는 나중에)
	TrunkRadius = 90,
	TrunkHeight = 300,
	TrunkSegments = 24, -- 기둥 둘레를 이루는 판 수 (각진 껍질 느낌)

	-- 뿌리 광장 (중앙 광장 = 뿌리 광장 안쪽, [확정])
	PlazaOuter = 190, -- 검토안: 180~200 중 190
	WalkwayOuter = 262, -- 광장 바깥 ~ 기지 앞 통로
	LowRootHeight = 2.5, -- 광장 안 뿌리: 걸어서 넘는 낮은 둔덕
	LowRootWidth = 18,
	WallRootHeight = 14, -- 기지 사이 뿌리 벽
	WallRootWidth = 14,
	WallRootOuter = 345,

	-- 개인 기지 12칸 [확정]
	BaseSockets = 12,
	BaseRadius = 300,
	BaseSize = 64,
	DepositRadius = 30,
	BaseColors = {
		Color3.fromRGB(230, 70, 70), Color3.fromRGB(245, 200, 60), Color3.fromRGB(90, 200, 90),
		Color3.fromRGB(60, 200, 200), Color3.fromRGB(70, 110, 230), Color3.fromRGB(170, 90, 220),
		Color3.fromRGB(240, 140, 60), Color3.fromRGB(240, 120, 180), Color3.fromRGB(150, 220, 80),
		Color3.fromRGB(80, 160, 240), Color3.fromRGB(200, 200, 200), Color3.fromRGB(120, 90, 60),
	},

	-- 층 (Y = 발판 윗면 높이). 목표: 1층 8~12초, 2층 20~30초 (기본 등반속도 9 기준 약 10.6초 / 24.4초)
	DeckThickness = 4,
	Floors = {
		{
			Id = 1,
			Name = "1층 새싹 지대",
			Y = 95,
			RingOuter = 145, -- 기둥 둘레 원형 발판 (휴식 공간 겸 등반 도착점)
			BranchAngles = { 0, 90, 180, 270 },
			BranchOuter = 230,
			BranchWidth = 36,
			Color = Color3.fromRGB(120, 200, 80),
		},
		{
			Id = 2,
			Name = "2층 바나나 정글",
			Y = 220,
			RingOuter = 125,
			BranchAngles = { 45, 135, 225, 315 },
			BranchOuter = 230,
			BranchWidth = 32,
			Color = Color3.fromRGB(200, 210, 60),
		},
	},

	-- 새싹 가지 [확정 V2.2]: 첫 원숭이를 약 5초 등반으로 얻는 연습 단계. 수호자·문 없음.
	-- 기둥 밑 3곳에 부채꼴 발판. 기본 속도 9로 약 4초 (붙기 0.25초 포함)
	Sprout = {
		Name = "새싹 가지",
		Y = 42,
		Angles = { 60, 180, 300 },
		Span = 36, -- 부채꼴 각도 폭
		Outer = 132,
		Color = Color3.fromRGB(170, 230, 110),
	},

	-- 이동 [확정: 지상 28, 나무 위 22 고정, 등반력은 수직 이동에만]
	GroundWalkSpeed = 28,
	TreeWalkSpeed = 22,
	GroundMaxY = 8, -- 이 높이 아래는 지상

	-- 등반
	Climb = {
		BaseSpeed = 9, -- C0
		SpeedPresets = { 9, 20, 35, 50, 65 }, -- 조작감 시험용 버튼
		DownMult = 1.6, -- 기둥·덩굴 내려가기
		SideMult = 0.6, -- 기둥에서 옆으로
		SurfaceOffset = 2.2, -- 기둥 표면에서 몸 중심까지
		AttachDistance = 4.5, -- 이 거리 안이면 붙을 수 있음
		AutoAttachPushSeconds = 0.25, -- 기둥 쪽으로 이만큼 밀면 자동으로 붙음
		VineGrabDistance = 3.5,
		VineAutoGrabWhileFalling = 3.0, -- 떨어지다 덩굴에 닿으면 자동으로 잡음
		ServerSpeedTolerance = 1.35, -- 서버 검증: 허용 수직 속도 배율 (시험 단계는 기록만)
	},

	-- 카메라
	Camera = {
		ClimbDistance = 17,
		ClimbHeight = 3,
		LookAhead = 5, -- 오를 땐 위, 내려갈 땐 아래를 본다
		SlideBack = 15,
		SlideUp = 6,
		Smooth = 8,
	},

	-- 미끄럼틀 (경로는 Geometry가 계산)
	Slide = {
		Speed = 55,
		Width = 10,
		ExitSpeed = 20,
	},

	-- 낙하 방지 [시험값: 20 / 45 유지]
	Fall = {
		WarnDrop = 8, -- 노랑 시작 (표시만)
		StruggleDrop = 20, -- 착지 시 발버둥 +40%
		StruggleAdd = 0.4,
		EscapeDrop = 45, -- 착지 시 원숭이 탈출(실패)
		NetStruggleAdd = 0.5, -- 잎 그물: 운반 1회당 1번 실패 대신
		CarryFallSpeedCap = 30, -- 운반 중 낙하 최고 속도 (대응 시간 확보)
		Tutorial = {
			FallSpeedCap = 18,
			DropMult = 1.5, -- 기준 높이 × 1.5
			ExtraNetSaves = 1, -- 그물 구조 1번 더
		},
	},

	-- 원숭이 (시험용: 서버 공통 생성, 먼저 들어 올린 사람만 획득)
	Monkey = {
		PickupHold = 0.6,
		PickupDistance = 9,
		RespawnSeconds = 10,
		StrugglePerSec = 0.015,
		BananaCalm = 0.45,
		BananaCooldown = 1,
	},

	-- 큰부리새 (1층). 서식지당 최대 3마리: 대장 1 + 새끼 2 [설계 검토 5번]
	Toucan = {
		Count = 3,
		Scales = { 2.0, 1.3, 1.3 },
		NestAngle = 45,
		NestRadius = 112,
		FlySpeed = 26,
		WakeSeconds = 0.9,
		FollowHeight = 9,
		FollowBack = 10,
		AttackRange = 26,
		AttackInterval = 2.6,
		TelegraphSeconds = 0.9,
		DiveSeconds = 0.35,
		DiveRadius = 5,
		RecoverSeconds = 1.0,
		ChaseMaxSeconds = 30,
	},

	-- 수호자가 없는 2층은 시험 범위 밖 (고릴라는 이후)
}
