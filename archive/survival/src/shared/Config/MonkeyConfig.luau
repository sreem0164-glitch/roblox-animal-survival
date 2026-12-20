-- 원숭이 설정. 숫자는 전부 테스트용 [제안] 값이다.
-- 플레이어 기본 걷기 속도는 16이다.
return {
	-- 습격 타이밍
	FirstRaidDelay = 20, -- 테스트용. 기획상 초보자 보호는 360초(6분)
	RaidCooldown = 45, -- 습격 한 번 끝난 뒤 다음 습격까지
	MinLootToRaid = 3, -- 상자에 나무가 이만큼 있어야 습격한다
	MaxStealAmount = 8, -- 한 번에 훔치는 최대량

	-- 속도
	WalkSpeed = 9, -- 정찰하러 갈 때
	ApproachSpeed = 14, -- 상자로 달려들 때
	FleeSpeedWithLoot = 12.5, -- 나무를 들고 도망칠 때 (플레이어보다 느리게)
	EscapeSpeed = 17, -- 빈손으로 도망칠 때 (플레이어보다 빠르게)
	ClimbSpeed = 7, -- 벽·나무 타는 속도

	-- 행동
	ScoutSeconds = 5, -- 나무 위에서 지켜보는 시간
	GuardRadius = 10, -- 상자 근처 이 거리 안에 사람이 있으면 습격하지 않고 기다린다 (0이면 끔)
	GiveUpSeconds = 20, -- 지키는 사람이 계속 있으면 이 시간 뒤 포기
	ClapCount = 3,
	ClapInterval = 0.7,
	StealSeconds = 1.5, -- 상자를 뒤지는 시간 (이때 잡으면 빈손으로 쫓아낸다)
	CatchRadius = 4.5, -- 플레이어가 이 거리 안에 들어오면 잡힌 것

	-- 도망칠 때 옆으로 피하기
	JukeIntervalMin = 2.5,
	JukeIntervalMax = 4.0,
	JukeDuration = 0.45,
	JukeAngle = 65, -- 도

	-- 나무 위 정찰 높이
	PerchHeight = 8,

	-- 안전장치
	MaxClimbSeconds = 8, -- 벽 타기가 이보다 오래 걸리면 반대편으로 옮긴다
	StateTimeout = 45, -- 한 행동이 이보다 오래 걸리면 포기하고 돌아간다

	-- 소리 (rbxassetid 숫자만 넣는다. 비어 있으면 소리 없음)
	Sounds = {
		Clap = "",
		Steal = "",
		Caught = "",
	},

	ShowStateLabel = true, -- 원숭이 머리 위에 현재 행동 표시 (테스트용)
}
