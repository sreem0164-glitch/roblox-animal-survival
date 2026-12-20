-- 게임 전체 설정. 모든 수치는 [테스트 가정]이며 여기서 바꾼다.
return {
	Version = "Prototype 1",
	Title = "원숭이 보호구역", -- [확정] 제목. "몰래 데려오기" 등 검색어는 게임 설명에 넣는다
	EnglishTitle = "Monkey Sanctuary", -- [가정] 같은 이름 게임/상표 확인 전 임시

	-- 서버 정원 [확정 8명]. Studio 게임 설정의 Max Players도 같은 값으로 맞춘다.
	MaxPlayers = 8,
	-- 기지 소켓 수. 12명 확장 구조 [확정]. 정원보다 크거나 같아야 한다.
	BaseSockets = 12,

	-- 맵 (스터드)
	PlazaRadius = 50,
	RingRadius = 170, -- 기지 중심이 놓이는 원
	HubRadius = 250, -- 이 반경 안은 "기지 구역" (속도 통일)
	GroundSize = 1500,

	-- 이동속도 [확정]
	HubWalkSpeed = 28, -- 개인 기지, 타인 기지, 공용 통로
	StolenCarryWalkSpeed = 22.4, -- 남의 원숭이를 운반 중일 때 어느 구역이든

	-- 무료 기지 귀환 [확정: 쿨다운 90초, 준비 2초는 테스트]
	Recall = {
		Cooldown = 90,
		ChannelSeconds = 2,
		CancelOnMove = false, -- true면 준비 중 4스터드 이상 움직이면 취소
	},

	-- 기절 (수호자에게 잡혔을 때)
	StunSeconds = 2,

	-- 약탈 (프로토타입 2에서 사용. 설정만 미리 둔다)
	Raid = {
		Enabled = false,
		StealHoldSeconds = 3,
		VictimShieldSeconds = 300, -- 약탈 성공 후 피해 기지 보호
		SameAttackerCooldown = 900, -- 같은 공격자 → 같은 피해자 재약탈 제한
		BeginnerProtectSeconds = 1800, -- 최초 누적 플레이 30분
		RebirthGapLimitEnabled = false, -- [확정] 초기 비활성
		RebirthGapLimit = 10,
	},

	-- 저장
	Save = {
		DataStoreName = "SAM_Profile_v1",
		AutoSaveSeconds = 60,
		LockTimeoutSeconds = 90, -- 다른 서버의 잠금이 이보다 오래되면 무시
		LoadRetries = 3,
	},

	Debug = {
		ShowGuardianState = true,
	},
}
