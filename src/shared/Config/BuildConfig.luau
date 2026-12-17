return {
	-- 기지: 보관 상자를 가운데 두고 네 변에 벽 칸이 있다
	BaseHalfSize = 12, -- 기지 한 변 = 24 스터드
	SegmentsPerSide = 3,
	GateSide = "South", -- 입구가 있는 변 (스폰 쪽)
	GateIndex = 2, -- 그 변의 몇 번째 칸을 입구로 비워 둘지

	Wall = {
		Cost = 3, -- 나무
		RefundOnRemove = 1,
		Width = 8,
		Height = 8, -- 플레이어 점프(약 7.2)로 못 넘는 높이
		Thickness = 1,
		BuildHoldSeconds = 0.3,
		RemoveHoldSeconds = 1.0,
	},
}
