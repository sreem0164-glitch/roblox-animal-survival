-- 개인 기지 배치 (기지 로컬 좌표: +Z = 입구 쪽(광장 방향), -Z = 뒤쪽). 모두 [테스트 가정].
return {
	Size = 64,
	FenceHeight = 3,
	DepositRadius = 30, -- 기지 중심에서 이 안에 들어오면 운반 성공

	-- 구역 사각형 (중심 x, z, 폭, 깊이)
	PlayZone = { X = 0, Z = 4, W = 40, D = 26 },
	ProtectZone = { X = 0, Z = -22, W = 30, D = 12 },

	CollectPad = { X = 0, Z = 27 }, -- 입구 수금 패드
	RecallPoint = { X = 0, Z = 22 },
	Treadmill = { X = 25, Z = 6, W = 8, D = 16 },
	TreadmillConsole = { X = 25, Z = 17 },
	BananaTree = { X = -26, Z = 18 },
	-- 서식지 시설 받침대 (Tier 순서)
	FacilityPads = {
		{ Tier = 0, X = -25, Z = 0, Name = "바나나 나무 놀이터" },
		{ Tier = 1, X = -25, Z = -10, Name = "맹그로브 놀이터" },
	},
	-- 소켓 사용 순서 (12개 중 고르게 퍼지도록)
	SocketOrder = { 1, 7, 4, 10, 2, 8, 5, 11, 3, 9, 6, 12 },
}
