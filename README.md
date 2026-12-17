# roblox-animal-survival

로블록스 게임. 동물이 인간을 지배한 세상에서 기지를 짓고 버티는 협동 생존 게임 (가칭: 인간 출입 금지).

## 지금 버전
**Prototype 0.1** — 원숭이 약탈 + 기초 건축 (코드 작성 완료, Studio 테스트 전)

## 문서
- 기획: [docs/기획.md](docs/기획.md)
- 벤치마킹: [docs/벤치마킹.md](docs/벤치마킹.md)
- Rojo 설치·실행: [docs/ROJO_SETUP.md](docs/ROJO_SETUP.md)
- 0.1 테스트 체크리스트: [docs/TEST_CHECKLIST_0.1.md](docs/TEST_CHECKLIST_0.1.md)
- 할 일: [TASKS.md](TASKS.md) / 변경 기록: [CHANGELOG.md](CHANGELOG.md)

## 코드 구조
```
src/
├── shared/Config/        밸런스 수치 (여기 숫자만 바꿔서 조정)
│   ├── GameConfig.luau
│   ├── ResourceConfig.luau
│   ├── BuildConfig.luau
│   └── MonkeyConfig.luau
├── server/               ServerScriptService > Server
│   ├── Main.server.luau  진입점
│   ├── Services/         맵, 인벤토리, 나무, 벽, 상자, 자루, 알림
│   ├── AI/               원숭이 모델, 원숭이 AI
│   └── Util/             공통 함수, 요청 빈도 제한
└── client/               StarterPlayerScripts > Client
    ├── Main.client.luau
    └── Controllers/HUD.luau
```

모든 게임 판정(채집, 인벤토리, 건축, 약탈)은 서버에서 처리한다. 클라이언트는 화면만 그린다.
