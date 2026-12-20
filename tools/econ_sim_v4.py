"""원숭이 보호구역 경제 시뮬레이터 v4 — 켜 두기(자리 비움) 훈련 반영 (기획 검토용, 게임 코드 아님)

v3(tools/econ_sim_v3.py)의 공식·층·도감·리프트를 그대로 쓰고 아래만 바꾼다. 모든 수치는 [가정].
  - 하루 생활: 직접 플레이 + 저녁 식사 중 켜 두기 + 잘 때 켜 두기(또는 오프라인 훈련)
  - 켜 두면 훈련장에서 계속 훈련한다 (원숭이 수입도 계속 들어옴)
  - 운반 스피드 경험치를 크게 줄임: 원숭이 = 돈, 훈련 = 스피드
  - 9~12층(가정) 추가: 문 숫자 ×10 계속
  - 훈련 2배 게임패스 비교

실행 예
  python3 tools/econ_sim_v4.py                       잘 때 켜 둠, 하루 직접 플레이 2시간
  python3 tools/econ_sim_v4.py --sleep=offline       잘 때 끄고 오프라인 훈련(30%, 최대 8시간)
  python3 tools/econ_sim_v4.py --sleep=none          잘 때 아무것도 없음
  python3 tools/econ_sim_v4.py --pass2x              훈련 2배 게임패스
  python3 tools/econ_sim_v4.py --active=1 --days=30
"""
import math
import statistics
import sys

import econ_sim_v3 as v3

ARGS = v3.ARGS
DAYS = int(ARGS.get("--days", 30))
SEEDS = int(ARGS.get("--seeds", 12))
SLEEP = ARGS.get("--sleep", "online")    # online | offline | none
ACTIVE_H = float(ARGS.get("--active", 2))  # 하루 직접 플레이 시간
MEAL_H = float(ARGS.get("--meal", 0.5))    # 저녁 식사 중 켜 두기
SLEEP_H = 8.0
OFFLINE_RATE, OFFLINE_CAP_H = 0.30, 8.0
PASS2X = "--pass2x" in ARGS

# 운반 경험치 축소 (v3: 3초분 × (층+1))
v3.XP_CARRY_SEC = 0.5

# 9~12층 추가 (가정): 높이·목표초·수입 ×9·문 ×10
for i, (nm, h, t) in enumerate([("9층 무지개 다리", 1980, 47), ("10층 구름 왕궁", 2330, 49),
                                ("11층 달빛 가지", 2700, 51), ("12층 세계수 꼭대기", 3100, 53)]):
    v3.FLOORS.append((nm, h, t, 1.15, v3.FLOORS[-1][4] * 9))
    v3.GATE.append(v3.GATE[-1] * 10)
v3.N = len(v3.FLOORS)
v3.REQ_TABLE.extend([8, 8, 9, 9, 10, 10, 11, 11, 12])

# 하루 일정 (시각, 상태) — 0~24시
# 0~6 잠 / 6~16 학교·외출(꺼짐) / 16~16+A 직접 플레이 / 저녁 식사 켜 두기 / 꺼짐 / 22~24 잠
def schedule():
    a = ACTIVE_H
    s = [(0, "sleep"), (6, "off"), (16, "active"), (16 + a / 2, "meal"), (16 + a / 2 + MEAL_H, "active"),
         (16 + a + MEAL_H, "off"), (22, "sleep")]
    return s


SCHED = schedule()


def state_at(t):
    h = (t / 3600) % 24
    cur = SCHED[0][1]
    nxt = 24
    for i, (start, st) in enumerate(SCHED):
        if h >= start:
            cur = st
            nxt = SCHED[i + 1][0] if i + 1 < len(SCHED) else 24
    return cur, (nxt - h) * 3600


class Player(v3.Player):
    # G가 늘어난 양만 누적 (환생으로 0이 되는 건 제외) → 켜 두기/직접 플레이 비율 계산용
    @property
    def G(self):
        return self._G

    @G.setter
    def G(self, v):
        old = getattr(self, "_G", 0.0)
        if v > old:
            self.gain_acc = getattr(self, "gain_acc", 0.0) + (v - old)
        self._G = v

    def __init__(self, seed):
        self.afk_G = 0.0
        self.active_G = 0.0
        self.afk_time = 0.0
        self.offline_bank = 0.0
        self.active_time = 0.0
        super().__init__(seed)

    def gain(self):
        return super().gain() * (2 if PASS2X else 1)

    def tick(self):
        st, left = state_at(self.t)
        if st == "active":
            if self.offline_bank > 0:
                # 다시 들어오면 오프라인 훈련분을 한 번에 받음
                self.G += self.offline_bank
                self.afk_G += self.offline_bank
                self.offline_bank = 0
            a0 = getattr(self, "gain_acc", 0.0)
            t0 = self.t
            self.step()
            self.active_G += self.gain_acc - a0
            self.active_time += self.t - t0
            return
        dt = min(left, 600.0)
        online = st == "meal" or (st == "sleep" and SLEEP == "online")
        if online:
            g = self.gain() * dt
            self.G += g
            self.afk_G += g
            self.afk_time += dt
            self.train_time += dt
            self.coins += self.income() * dt
            self.spend()
        elif st == "sleep" and SLEEP == "offline":
            cap = OFFLINE_CAP_H * 3600
            self.offline_bank += self.gain() * dt * OFFLINE_RATE if self.offline_secs() < cap else 0
            self._off = getattr(self, "_off", 0) + dt
        if st != "sleep":
            self._off = 0
        self.t += dt

    def offline_secs(self):
        return getattr(self, "_off", 0)


def fmt_day(sec):
    if sec is None:
        return "도달 못 함"
    d = sec / 86400
    return f"{d:.1f}일차"


def med(xs):
    xs = [x for x in xs if x is not None]
    return statistics.median(xs) if xs else None


def main():
    print(f"잠={SLEEP}  직접 플레이 {ACTIVE_H:g}시간/일  식사 켜 두기 {MEAL_H:g}시간  훈련2배={'ON' if PASS2X else 'OFF'}"
          f"  운반경험치 {v3.XP_CARRY_SEC}초분  {DAYS}일  시드 {SEEDS}  (중앙값)\n")
    print("[층별 문 숫자]")
    print("  " + "  ".join(f"{v3.FLOORS[n][0].split()[0]} {v3.fmt(v3.GATE[n])}" for n in range(2, v3.N)))
    runs = []
    daily = []
    for s in range(SEEDS):
        p = Player(s)
        snaps = []
        day = 1
        while p.t < DAYS * 86400:
            p.tick()
            while p.t >= day * 86400:
                snaps.append((day, p.R, p.facility, p.best(), p.G, v3.speed(p.G, p.R), p.income(),
                              p.afk_G / max(1, p.afk_G + p.active_G)))
                day += 1
        runs.append(p)
        daily.append(snaps)

    print("\n[이정표] (하루 = 24시간, 직접 플레이는 오후)")
    keys = ["첫 원숭이"] + [f"{v3.FLOORS[n][0]} 첫 성공" for n in range(2, v3.N)] + [f"환생 {r}회" for r in (1, 5, 10, 20, 30)]
    for k in keys:
        vals = [p.events.get(k) for p in runs]
        hit = sum(v is not None for v in vals)
        print(f"  {k:<20} " + (f"{DAYS}일 안에 도달 못 함" if hit == 0 else f"{fmt_day(med(vals)):>9}  ({hit}/{SEEDS})"))

    print("\n[날짜별 상태]  (하루가 끝난 시점)")
    print("  날     환생  주력 층              스피드G    속도      수입/초   스피드 중 켜두기 비율")
    for d in (1, 2, 3, 5, 7, 10, 14, 21, 30):
        rows = [sn[d - 1] for sn in daily if len(sn) >= d]
        if not rows:
            continue
        print(f"  {d:>3}일 {med(r[1] for r in rows):>5.0f}  {v3.FLOORS[int(med(r[3] for r in rows))][0]:<18}"
              f" {v3.fmt(med(r[4] for r in rows)):>9} {med(r[5] for r in rows):>6.1f} {v3.fmt(med(r[6] for r in rows)):>11}"
              f" {med(r[7] for r in rows) * 100:>10.0f}%")

    act = med(p.active_time for p in runs) / 3600
    afk = med(p.afk_time for p in runs) / 3600
    print(f"\n[접속 시간] 직접 플레이 {act:.0f}시간 / 켜 두기 {afk:.0f}시간 ({DAYS}일 합계)")


if __name__ == "__main__":
    main()
