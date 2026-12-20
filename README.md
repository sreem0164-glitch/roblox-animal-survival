# 원숭이 보호구역 (Monkey Sanctuary, 임시 영문명) — 브랜치 `feature/steal-a-monkey`

야생 서식지에서 원숭이를 몰래 데려와 내 기지에서 키우고, 러닝머신으로 빨라져 더 위험한 서식지에 도전하는 게임.

## 지금 버전
**Prototype 1** — 코드 작성 완료, **Roblox Studio 테스트 전**. 약탈(플레이어끼리)은 Prototype 2.

## 문서
- 기획: [V1.2 (최신 변경)](docs/원숭이훔치기/기획서_V1.2.md) → [V1.1 (전체)](docs/원숭이훔치기/기획서_V1.1.md)
- Studio 테스트 체크리스트: [docs/원숭이훔치기/TEST_CHECKLIST_P1.md](docs/원숭이훔치기/TEST_CHECKLIST_P1.md)
- 벤치마킹: [docs/에그훔치기_벤치마킹.md](docs/에그훔치기_벤치마킹.md)
- 경제 시뮬레이터: `python tools/econ_sim.py --help`

## 코드 구조
```
src/shared/Config/   모든 수치 (GameConfig, EconomyConfig, BiomeConfig, MonkeyConfig, BaseConfig)
src/shared/          Formula, Format
src/server/          Main.server.luau + Services/ + Models/ + Util/
src/client/          Main.client.luau + Controllers/ (HUD, Feedback, Input)
```

## 생존 게임 (이전 프로젝트)
`archive/survival/` 에 그대로 보관한다. 이 브랜치의 `default.project.json`은 원숭이 훔치기만 불러오므로 두 게임 스크립트가 동시에 실행되지 않는다.
생존 게임을 다시 실행하려면 브랜치 `claude/lucid-pascal-0p2ooe`를 쓰거나 `rojo serve archive/survival/default.project.json`을 쓴다.
