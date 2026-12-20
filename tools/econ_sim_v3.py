"""원숭이 보호구역 경제 시뮬레이터 v3 — 세계수 구조 뼈대 (기획 검토용, 게임 코드 아님)

V2.2 결정을 반영한 첫 뼈대다. 모든 수치는 [가정]이며, 목적은 "구조가 맞물리는지" 보는 것이다.
  - 능력치는 스피드 하나 (훈련장 + 등반 경험치)
  - 층 입구는 눈에 보이는 문: 스피드 숫자 G가 문 숫자 이상이어야 들어감
  - 등반 속도 C(G) = 9 + a·G^b (거듭제곱), 상한 50, 환생마다 +1.5 (최대 65)
  - 새싹 가지(0단계) → 1층 → … → 8층
  - 층별 도감 5종: 완성 시 한 번 큰돈 + 그 층 수입 +5%
  - 정복한 층은 덩굴 리프트로 높이 75%까지 무료
  - 시설 상한(V1.2 cap 방식): 시설 단계보다 높은 층 원숭이는 시설 단계 수익만 냄
v2(평지)는 tools/econ_sim.py 에 그대로 있다.

실행 예
  python3 tools/econ_sim_v3.py
  python3 tools/econ_sim_v3.py --hours=120 --seeds=30
  python3 tools/econ_sim_v3.py --formula=log      (비교: 예전 로그 공식)

이 모델에 없는 것(측정 불가): 실제 조작 난이도, 길 찾기, 낙하 실패, 다른 플레이어와의 경쟁,
약탈, 이벤트, 오프라인 수익, 실제 재미.
"""
import math
import random
import statistics
import sys

ARGS = {a.split("=")[0]: (a.split("=", 1)[1] if "=" in a else True) for a in sys.argv[1:]}
HOURS = float(ARGS.get("--hours", 120))
SEEDS = int(ARGS.get("--seeds", 20))
FORMULA = ARGS.get("--formula", "log")   # log(기본, 층마다 문 ×10) | pow(거듭제곱 비교용)

# ------------------------------------------------------------------ 층 (가정)
# (이름, 높이, 첫 등반 목표초, 경로 굴곡, 원숭이 기본수익/초)
FLOORS = [
    ("새싹 가지", 42, 5, 1.0, 1.0),
    ("1층 새싹 지대", 95, 10, 1.0, 4.0),
    ("2층 바나나 정글", 220, 25, 1.0, 20.0),
    ("3층 폭포 정원", 400, 32, 1.15, 120.0),
    ("4층 벚꽃 숲", 600, 35, 1.15, 800.0),
    ("5층 얼어붙은 가지", 830, 37, 1.15, 6.0e3),
    ("6층 번개 구름", 1080, 40, 1.15, 5.0e4),
    ("7층 황금 수관", 1350, 42, 1.15, 4.5e5),
    ("8층 별빛 정원", 1650, 45, 1.15, 4.5e6),
]
N = len(FLOORS)

# ------------------------------------------------------------------ 등반 공식
C0, CAP0, CAP_PER_R, CAP_MAX = 9.0, 50.0, 1.5, 65.0
# a, b 는 제안 숫자(3층 문 20k → 3층 목표 속도, 4층 문 70k → 4층 목표 속도)에 맞춰 푼다
def need_speed(n):
    name, h, t, tort, _ = FLOORS[n]
    return h * tort / t

_c3, _c4 = need_speed(3), need_speed(4)
B_EXP = math.log((_c4 - C0) / (_c3 - C0)) / math.log(7e4 / 2e4)
A_COEF = (_c3 - C0) / (2e4 ** B_EXP)
# 로그형: C = 9 + K·log10(1 + G/G0). 문 숫자를 층마다 ×10으로 두고, 3층(20K)·4층(200K) 목표 속도에 맞춰 푼다
GATE_LOG = [0, 0, 1e3, 2e4, 2e5, 2e6, 2e7, 2e8, 2e9]
LOG_K = (_c4 - _c3) / math.log10(GATE_LOG[4] / GATE_LOG[3])
LOG_G0 = GATE_LOG[3] / 10 ** ((_c3 - C0) / LOG_K)


def speed(G, R=0):
    cap = min(CAP_MAX, CAP0 + CAP_PER_R * R)
    if FORMULA == "log":
        c = C0 + LOG_K * math.log10(1 + max(G, 0) / LOG_G0)
    else:
        c = C0 + A_COEF * max(G, 0) ** B_EXP
    return min(cap, c)


def G_for_speed(c):
    if FORMULA == "log":
        return LOG_G0 * (10 ** ((c - C0) / LOG_K) - 1)
    return ((c - C0) / A_COEF) ** (1 / B_EXP) if c > C0 else 0.0


# 문 숫자: 새싹·1층은 문 없음, 2층은 제안값 1k(첫 훈련 목표), 3층부터 목표 속도로 역산
GATE = GATE_LOG if FORMULA == "log" else [0, 0, 1e3] + [G_for_speed(need_speed(n)) for n in range(3, N)]

# ------------------------------------------------------------------ 운반·추격 (가정)
WALK_TO_TREE, WALK_HOME, SEARCH = 12.0, 12.0, 8.0
SLIDE_SPEED = 45.0
LIFT_SPEED = float(ARGS.get("--lift-speed", 200))   # 덩굴 리프트는 빠르게 쏘아 올리는 방식(초당 200)
LIFT_SHARE = float(ARGS.get("--lift-share", 0.85))
P_BASE = 0.95


def guardian_speed(n):
    if n == 0:
        return 0.0   # 새싹 가지: 수호자 없음
    return 0.95 * max(C0, speed(GATE[n]))


def success_p(G, R, n):
    if n == 0:
        return 0.98
    return P_BASE / (1 + math.exp(-(speed(G, R) - guardian_speed(n)) / 1.5))


def climb_seconds(G, R, n, revisit):
    _, h, _, tort, _ = FLOORS[n]
    c = speed(G, R)
    if revisit and n >= 1:
        return (1 - LIFT_SHARE) * h * tort / c + LIFT_SHARE * h / LIFT_SPEED
    return h * tort / c


def trip_seconds(G, R, n, revisit):
    return WALK_TO_TREE + climb_seconds(G, R, n, revisit) + SEARCH + FLOORS[n][1] / SLIDE_SPEED + WALK_HOME


# ------------------------------------------------------------------ 성장 (가정)
RARITY = [(0.60, 1), (0.25, 3), (0.10, 8), (0.045, 25), (0.005, 80)]
SPECIES_PER_FLOOR = 5
ALBUM_COINS_SEC = 600          # 도감 완성 = 그 층 원숭이 600초치 코인 (한 번)
ALBUM_INCOME = 0.05            # 그 층 수입 +5%
PLAY_SLOTS, STORAGE = 8, 20
TRAIN_GAIN0, TRAIN_GROWTH = 5.0, 1.35    # 훈련장 G/초 = 5 × 1.35^L × (1 + 0.3R)
TRAIN_COST0, TRAIN_COST_GROWTH = 20.0, 1.5
TRAIN_LV_PER_FLOOR = 4                   # 훈련 레벨 상한 = 4 × (시설 단계 + 1) + R
XP_CARRY_SEC = 3                         # 운반 성공 = 훈련 3초분 × (층+1)
REBIRTH_TRAIN, REBIRTH_INCOME = 0.30, 0.5
FACILITY_K = float(ARGS.get("--fk", 5000))
FACILITY_EXP = 1.75
FREE_FACILITY = {2}                      # [확정] 첫 2층 원숭이 지상 운반 시 2층 시설 무료
REQ_TABLE = [3, 3, 4, 4, 4, 5, 5, 5, 6, 6, 6, 7, 7, 7, 7]  # 환생 R→R+1 조건 시설 층. 이후 8
REBIRTH_K = float(ARGS.get("--rk", 2500))
REBIRTH_G = float(ARGS.get("--rg", 1.45))
KEEP_GAP = 3


def mult(R):
    return 1.0 + REBIRTH_INCOME * R


def req_facility(R):
    return REQ_TABLE[R] if R < len(REQ_TABLE) else N - 1


def rebirth_cost(R):
    return REBIRTH_K * FLOORS[req_facility(R)][4] * mult(R) * REBIRTH_G ** R


def facility_cost(n, R):
    return FACILITY_K * FLOORS[n][4] * mult(R) ** FACILITY_EXP


def train_cost(L):
    return TRAIN_COST0 * TRAIN_COST_GROWTH ** L


class Player:
    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.t = 0.0
        self.R = 0
        self.monkeys = []          # (층, 품질)
        self.album = [set() for _ in range(N)]
        self.album_done = [False] * N
        self.events = {}
        self.first_climb = {}      # 층 → 처음 오를 때 등반 초
        self.revisit_climb = {}    # 층 → 처음 다시 오를 때 등반 초
        self.train_time = 0.0
        self.trip_time = 0.0
        self.cycles = []
        self.new_cycle()

    def mark(self, key):
        self.events.setdefault(key, self.t)

    def new_cycle(self):
        self.coins = 0.0
        self.G = 0.0
        self.train_lv = 0
        self.facility = max(1, req_facility(self.R - 1) - KEEP_GAP) if self.R else 1
        self.visited = set()
        self.cyc = {"R": self.R, "start": self.t}

    def eff(self, m):
        n, q = m
        b = FLOORS[min(n, self.facility)][4] * q
        return b * (1 + ALBUM_INCOME if self.album_done[n] else 1)

    def income(self):
        vals = sorted((self.eff(m) for m in self.monkeys), reverse=True)
        return sum(vals[:PLAY_SLOTS + min(4, self.R // 5)]) * mult(self.R)

    def gain(self):
        return TRAIN_GAIN0 * TRAIN_GROWTH ** self.train_lv * (1 + REBIRTH_TRAIN * self.R)

    def allowed(self, n):
        return self.G >= GATE[n] and n <= self.facility + 1

    def best(self):
        best = 0
        for n in range(N):
            if not self.allowed(n):
                break
            if success_p(self.G, self.R, n) >= 0.55:
                best = n
        return best

    def blocked(self):
        nb = self.best() + 1
        return nb < N and nb <= self.facility + 1 and (self.G < GATE[nb] or success_p(self.G, self.R, nb) < 0.55)

    def step(self):
        n = self.best()
        if "첫 원숭이" not in self.events:
            n = 0   # 튜토리얼: 첫 원숭이는 새싹 가지
        if self.blocked() and self.rng.random() < 0.5:
            dt = 30.0
            self.G += self.gain() * dt
            self.train_time += dt
        else:
            revisit = n in self.visited
            c = climb_seconds(self.G, self.R, n, revisit)
            key = n
            if not revisit and key not in self.first_climb:
                self.first_climb[key] = c
            if revisit and key not in self.revisit_climb:
                self.revisit_climb[key] = c
            self.visited.add(n)
            dt = trip_seconds(self.G, self.R, n, revisit)
            self.trip_time += dt
            if self.rng.random() < success_p(self.G, self.R, n):
                self.catch(n)
        self.coins += self.income() * dt
        self.t += dt
        self.spend()

    def catch(self, n):
        x, acc, q = self.rng.random(), 0.0, 1
        for p, m in RARITY:
            acc += p
            if x < acc:
                q = m
                break
        q *= min(30.0, max(0.5, math.exp(self.rng.gauss(0, 0.99))))
        self.monkeys.append((n, q))
        if len(self.monkeys) > PLAY_SLOTS + 4 + STORAGE:
            self.monkeys.sort(key=lambda m: FLOORS[m[0]][4] * m[1], reverse=True)
            del self.monkeys[PLAY_SLOTS + 4 + STORAGE:]
        self.mark("첫 원숭이")
        self.mark(f"{FLOORS[n][0]} 첫 성공")
        self.G += self.gain() * XP_CARRY_SEC * (n + 1)
        self.album[n].add(self.rng.randrange(SPECIES_PER_FLOOR))
        if not self.album_done[n] and len(self.album[n]) == SPECIES_PER_FLOOR:
            self.album_done[n] = True
            self.coins += ALBUM_COINS_SEC * FLOORS[n][4] * mult(self.R)
            self.mark(f"도감 완성: {FLOORS[n][0]}")
        if n in FREE_FACILITY and self.facility == n - 1:
            self.facility = n
            self.mark("2층 시설(무료)")

    def spend(self):
        while True:
            if self.coins >= rebirth_cost(self.R) and self.facility >= req_facility(self.R):
                self.rebirth()
                return
            nf = self.facility + 1
            if nf < N and any(m[0] >= nf for m in self.monkeys) and self.coins >= facility_cost(nf, self.R):
                self.coins -= facility_cost(nf, self.R)
                self.facility = nf
                continue
            if (self.blocked() and self.coins >= train_cost(self.train_lv)
                    and self.train_lv < TRAIN_LV_PER_FLOOR * (self.facility + 1) + self.R):
                self.coins -= train_cost(self.train_lv)
                self.train_lv += 1
                self.mark("첫 훈련장 강화")
                continue
            return

    def rebirth(self):
        self.cyc["end"] = self.t
        self.cycles.append(self.cyc)
        self.R += 1
        self.mark(f"환생 {self.R}회")
        self.new_cycle()


def fmt_t(sec):
    if sec is None:
        return "도달 못 함"
    if sec < 60:
        return f"{sec:.0f}초"
    if sec < 3600:
        return f"{sec / 60:.1f}분"
    return f"{sec / 3600:.1f}시간"


def fmt(x):
    for u, v in (("T", 1e12), ("B", 1e9), ("M", 1e6), ("K", 1e3)):
        if x >= v:
            return f"{x / v:.1f}{u}"
    return f"{x:.0f}"


def med(xs):
    xs = [x for x in xs if x is not None]
    return statistics.median(xs) if xs else None


def main():
    print(f"공식={FORMULA}  " + (f"C = 9 + {A_COEF:.4f}·G^{B_EXP:.3f}" if FORMULA == "pow" else f"C = 9 + {LOG_K:.2f}·log10(1 + G/{LOG_G0:.0f})")
          + f"  상한 {CAP0:g}(+{CAP_PER_R:g}/환생, 최대 {CAP_MAX:g})  시드={SEEDS}  시간={HOURS:g}h  (중앙값)\n")
    print("[층별 문 숫자와 그때의 속도]  목표속도 = 높이 × 굴곡 ÷ 첫 등반 목표초")
    print("  층                높이  목표초  목표속도   문 숫자 G   문 통과 시 속도  수호자 속도")
    for n, (nm, h, t, tort, _) in enumerate(FLOORS):
        print(f"  {nm:<14} {h:>5} {t:>6} {need_speed(n):>9.1f} {fmt(GATE[n]):>10} {speed(GATE[n]):>13.1f} {guardian_speed(n):>11.1f}")

    runs = []
    for s in range(SEEDS):
        p = Player(s)
        snaps = {}
        cps = [5 / 60, 15 / 60, 0.5, 1, 3, 10, 30, 60, 120]
        i = 0
        while p.t < HOURS * 3600:
            p.step()
            while i < len(cps) and p.t >= cps[i] * 3600:
                snaps[cps[i]] = (p.R, p.facility, p.best(), p.income(), p.G, speed(p.G, p.R), p.train_time, p.trip_time)
                i += 1
        runs.append((p, snaps))

    print("\n[이정표]")
    keys = ["첫 원숭이", "첫 훈련장 강화"] + [f"{FLOORS[n][0]} 첫 성공" for n in range(N)] + ["2층 시설(무료)"] \
        + [f"도감 완성: {FLOORS[n][0]}" for n in range(4)] + [f"환생 {r}회" for r in (1, 2, 5, 10, 20)]
    for k in keys:
        vals = [p.events.get(k) for p, _ in runs]
        hit = sum(v is not None for v in vals)
        print(f"  {k:<22} " + (f"{HOURS:g}시간 안에 도달 못 함" if hit == 0 else f"{fmt_t(med(vals)):>10}  ({hit}/{SEEDS})"))

    print("\n[등반 시간 점검] 목표: 새 층 30~45초(1층 8~12, 2층 20~30), 다시 오르기 5~15초  (그 층을 처음 오를 때 / 처음 다시 오를 때)")
    for n in range(N):
        fc = med(p.first_climb.get(n) for p, _ in runs)
        rc = med(p.revisit_climb.get(n) for p, _ in runs)
        print(f"  {FLOORS[n][0]:<14} 처음 {('-' if fc is None else f'{fc:5.1f}초'):>7}   다시(리프트) {('-' if rc is None else f'{rc:5.1f}초'):>7}")

    print("\n[시점별 상태]")
    print("  시점    환생  시설  주력 층            수익/초   스피드G   속도  훈련비율")
    for cp in [5 / 60, 15 / 60, 0.5, 1, 3, 10, 30, 60, 120]:
        rows = [s[cp] for _, s in runs if cp in s]
        if len(rows) < SEEDS // 2:
            continue
        lab = f"{cp * 60:.0f}분" if cp < 1 else f"{cp:g}시간"
        share = med(r[6] / (r[6] + r[7]) if r[6] + r[7] else 0 for r in rows)
        print(f"  {lab:>6} {med(r[0] for r in rows):>5.0f} {med(r[1] for r in rows):>5.0f}  {FLOORS[int(med(r[2] for r in rows))][0]:<16}"
              f" {fmt(med(r[3] for r in rows)):>8} {fmt(med(r[4] for r in rows)):>9} {med(r[5] for r in rows):>6.1f} {share * 100:>7.0f}%")

    print("\n[환생 회차 길이]")
    for lo, hi in ((1, 3), (4, 10), (11, 20)):
        total = [c["end"] - c["start"] for p, _ in runs for c in p.cycles if lo <= c["R"] + 1 <= hi]
        if total:
            print(f"  R{lo}~{hi}: 회차 {fmt_t(med(total))} (n={len(total)})")


if __name__ == "__main__":
    main()
