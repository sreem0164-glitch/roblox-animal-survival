-- 게임 전체 설정. 숫자는 전부 테스트용 [제안] 값이다.
return {
	Version = "Prototype 0.1",

	Inventory = {
		MaxWood = 50,
	},

	Storage = {
		TransferAmount = 5, -- 상자에 한 번에 넣고 빼는 양
		ChestMax = 100,
		StashMax = 999, -- 원숭이 요새 보관함
	},

	Loot = {
		Lifetime = 120, -- 원숭이가 떨어뜨린 나무를 아무도 안 주우면 이 시간 뒤 요새로 돌아간다
	},

	-- 0.1에서는 사용하지 않는다 (0.4 생존 시스템에서 사용)
	DayLengthSeconds = 240,
}
