"""원숭이 훔치기! 경제 시뮬레이터 v2 (기획 검토용, 게임 코드 아님)

모든 수치는 [테스트 가정]이다. 게임 쪽 같은 값은 src/shared/Config/EconomyConfig.luau 에 있다.
v1(기획서 V1.1 결과)은 git 커밋 9d620b6 에 있다.

실행 예
  python3 tools/econ_sim.py                 기본(시설 상한) 보고서
  python3 tools/econ_sim.py --mode=eff:0.1  시설 없을 때 원래 수익의 10%를 주는 방식
  python3 tools/econ_sim.py --mode=none     상한 없음
  python3 tools/econ_sim.py --hours=200 --seeds=20 --no-speedxp

이 모델에 없는 것(측정 불가): 약탈, 이벤트, 합성, 오프라인 수익,
플레이어 실력 차이, 실제 재미, 실제 조작 난이도, 바나나·발버둥 실패.
"""
import math
import random
import statistics
import sys

ARGS = {a.split("=")[0]: (a.split("=", 1)[1] if "=" in a else True) for a in sys.argv[1:]}
MODE = ARGS.get("--mode", "cap")          # cap | none | eff:<비율>
HOURS = float(ARGS.get("--hours", 200))
SEEDS = int(ARGS.get("--seeds", 20))
SPEED_XP = "--no-speedxp" not in ARGS

# ------------------------------------------------------------------ 서식지 (가정)
# (이름, 기본수익/s, 민첩 조건, 해금 리버스, 순환로→입구 거리, 내부 체류초)
BIOMES = [
    ("바나나 숲", 1.0, 0, 0, 120, 20),
    ("맹그로브 늪", 25.0, 300, 0, 220, 22),
    ("사막 유적", 625.0, 6e3, 0, 340, 25),
    ("설산 온천", 1.5625e4, 1.2e5, 1, 480, 28),
    ("화산섬", 3.90625e5, 2.5e6, 2, 640, 30),
    ("구름 사원", 9.765625e6, 6e7, 4, 820, 32),
    ("달 바나나 기지", 2.44140625e8, 2e9, 6, 1020, 35),
]
for i, (nm, rreq, areq) in enumerate([
    ("각성 숲", 9, 1e10), ("각성 늪", 13, 5e10), ("각성 사막", 18, 2.5e11),
    ("각성 설산", 25, 1e12), ("각성 화산", 34, 4e12), ("각성 구름", 46, 1.5e13),
    ("각성 달", 60, 6e13)]):
    BIOMES.append((nm, BIOMES[6][1] * 25 ** (i + 1), areq, rreq, BIOMES[i][4], BIOMES[i][5] + 5))

RARITY = [(0.60, 1, "일반"), (0.25, 3, "희귀"), (0.10, 8, "에픽"), (0.045, 25, "전설"), (0.005, 80, "신화")]
MUTATION = [(0.001, 5), (0.005, 3), (0.015, 2), (0.05, 1.5)]
WEIGHT_SIGMA, WEIGHT_MIN, WEIGHT_MAX = 0.99, 0.5, 30.0

# ------------------------------------------------------------------ 성장 (가정)
PLAY_SLOTS, PROTECT_SLOTS, PROTECT_RATE, STORAGE = 8, 2, 0.70, 20
SLOT_UPGRADES = [(1, 2e3), (2, 6e4), (3, 2e6), (4, 6e7)]   # (누적 추가 칸, 코인 × 수익배율)
TRAIN_GAIN0, TRAIN_GROWTH = 4.0, 1.32       # 러닝머신 민첩/초 = 4 × 1.32^L × (1 + 0.3R)
TRAIN_COST0, TRAIN_COST_GROWTH = 15.0, 1.45
TRAIN_LV_PER_TIER = 5                       # 러닝머신 레벨 상한 = 5 × (시설 단계 + 1) + floor(0.5 × R)
TRAIN_LV_PER_REBIRTH = 0.5                  # 리버스 2회마다 상한 +1
REBIRTH_TRAIN = 0.30
REBIRTH_INCOME = 0.5                        # 수익 배율 M = 1 + 0.5R
FACILITY_K = 1500.0                         # 시설 비용 = K × B_b × M^FACILITY_EXP
FACILITY_EXP = 1.75
FREE_FACILITY = {1}                         # 첫 늪 원숭이 운반 시 늪 시설 무료 (확정)
KEEP_GAP = 3                                # (리버스 조건 단계 - 3) 이하 시설 유지
REQ_TABLE = [2, 3, 3, 4, 4, 5, 5, 6, 6, 6]  # R→R+1 조건 시설 단계. 이후는 최고 해금 단계
REBIRTH_K = 400.0                           # 리버스 비용 = K × B_req × M × g(R)
G_EARLY, G_LATE, G_SWITCH = 1.3, 1.18, 25   # g(R) = 1.3^min(R,25) × 1.18^max(0,R-25)

# 속도 경험치 (러닝머신 외)
XP_CARRY_SEC = 2       # 운반 성공 1회 = 훈련 2초분 × (서식지 단계+1)
XP_ESCAPE_SEC = 1      # 수호자 추격 탈출 = 훈련 1초분 (숲 제외, 성공한 원정을 탈출로 근사)
XP_NEW_BIOME_SEC = 20 # 새 서식지 첫 도달 = 훈련 20초분 (회차마다)


def speed(a):
    return min(92.0, 16.0 + 5.5 * math.log10(1.0 + a))


def guardian_speed(b):
    return max(14.0, 0.97 * speed(BIOMES[b][2]))


def success_p(a, b):
    return 0.97 / (1.0 + math.exp(-(speed(a) - guardian_speed(b)) / 1.2))


def trip_seconds(a, b):
    return 2 * BIOMES[b][4] / speed(a) + BIOMES[b][5] + 5


def mult(R):
    return 1.0 + REBIRTH_INCOME * R


def top_unlocked(R):
    return max(b for b, row in enumerate(BIOMES) if R >= row[3])


def req_facility(R):
    return min(REQ_TABLE[R], top_unlocked(R)) if R < len(REQ_TABLE) else top_unlocked(R)


def kept_facility(R):
    return max(0, req_facility(R) - KEEP_GAP)


def g(R):
    return G_EARLY ** min(R, G_SWITCH) * G_LATE ** max(0, R - G_SWITCH)


def rebirth_cost(R):
    return REBIRTH_K * BIOMES[req_facility(R)][1] * mult(R) * g(R)


def facility_cost(b, R):
    return FACILITY_K * BIOMES[b][1] * mult(R) ** FACILITY_EXP


def train_cost(L):
    return TRAIN_COST0 * TRAIN_COST_GROWTH ** L


def roll(rng, b):
    x, acc, r = rng.random(), 0.0, 1
    for p, m, _ in RARITY:
        acc += p
        if x < acc:
            r = m
            break
    w = min(WEIGHT_MAX, max(WEIGHT_MIN, math.exp(rng.gauss(0, WEIGHT_SIGMA))))
    y, acc, mu = rng.random(), 0.0, 1.0
    for p, m in MUTATION:
        acc += p
        if y < acc:
            mu = m
            break
    return (b, r * w * mu, r)


class Player:
    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.t = 0.0
        self.R = 0
        self.monkeys = []
        self.events = {}
        self.train_time = 0.0
        self.trip_time = 0.0
        self.free_used = set()
        self.cycles = []
        self.prev_req = 0
        self.new_cycle()

    def mark(self, key):
        self.events.setdefault(key, self.t)

    def new_cycle(self):
        self.coins = 0.0
        self.train_lv = 0
        self.facility = kept_facility(self.R) if self.R else 0
        self.agility = BIOMES[self.facility][2] * 1.2 if self.facility else 0.0
        self.extra_slots = 0
        self.slot_up = 0
        self.visited = set(range(self.facility + 1))
        self.cyc = {"R": self.R, "start": self.t, "recovered": None if self.R else self.t, "reached": None}

    def eff(self, m):
        b, q, _ = m
        if MODE == "none" or b <= self.facility:
            return BIOMES[b][1] * q
        if MODE == "cap":
            return BIOMES[self.facility][1] * q
        rate = float(MODE.split(":")[1])
        return max(BIOMES[self.facility][1] * q, BIOMES[b][1] * q * rate)

    def income(self):
        vals = sorted((self.eff(m) for m in self.monkeys), reverse=True)
        n = PLAY_SLOTS + self.extra_slots + min(4, self.R // 5)
        return (sum(vals[:PROTECT_SLOTS]) * PROTECT_RATE
                + sum(vals[PROTECT_SLOTS:PROTECT_SLOTS + n])) * mult(self.R)

    def add(self, m):
        self.monkeys.append(m)
        cap = PROTECT_SLOTS + PLAY_SLOTS + 8 + STORAGE
        if len(self.monkeys) > cap:
            self.monkeys.sort(key=lambda x: BIOMES[x[0]][1] * x[1], reverse=True)
            del self.monkeys[cap:]

    def gain(self):
        return TRAIN_GAIN0 * TRAIN_GROWTH ** self.train_lv * (1 + REBIRTH_TRAIN * self.R)

    def allowed(self, b):
        return self.R >= BIOMES[b][3] and (MODE != "cap" or b <= self.facility + 1)

    def best(self):
        best = 0
        for b in range(len(BIOMES)):
            if not self.allowed(b):
                break
            if success_p(self.agility, b) >= 0.55:
                best = b
        return best

    def blocked(self):
        nb = self.best() + 1
        return nb < len(BIOMES) and self.allowed(nb) and success_p(self.agility, nb) < 0.55

    def step(self):
        b = self.best()
        if self.blocked() and self.rng.random() < 0.5:
            dt = 30.0
            self.agility += self.gain() * dt
            self.train_time += dt
        else:
            dt = trip_seconds(self.agility, b)
            self.trip_time += dt
            if b not in self.visited:
                self.visited.add(b)
                if SPEED_XP:
                    self.agility += self.gain() * XP_NEW_BIOME_SEC
            if self.rng.random() < success_p(self.agility, b):
                m = roll(self.rng, b)
                self.add(m)
                self.mark("첫 원숭이")
                if b == 1:
                    self.mark("첫 늪 원숭이")
                if m[2] >= 3:
                    self.mark("첫 희귀 이상")
                if SPEED_XP:
                    self.agility += self.gain() * (XP_CARRY_SEC * (b + 1) + (XP_ESCAPE_SEC if b else 0))
                if b in FREE_FACILITY and b not in self.free_used and self.facility == b - 1:
                    self.free_used.add(b)
                    self.facility = b
                    self.mark("늪 시설(무료)")
        self.coins += self.income() * dt
        self.t += dt
        if self.cyc["recovered"] is None and self.facility >= self.prev_req:
            self.cyc["recovered"] = self.t
        if self.cyc["reached"] is None and self.facility >= req_facility(self.R):
            self.cyc["reached"] = self.t
        self.spend()

    def spend(self):
        while True:
            if self.coins >= rebirth_cost(self.R) and self.facility >= req_facility(self.R):
                self.rebirth()
                return
            nf = self.facility + 1
            if (nf < len(BIOMES) and self.R >= BIOMES[nf][3]
                    and any(m[0] >= nf for m in self.monkeys)
                    and self.coins >= facility_cost(nf, self.R)):
                self.coins -= facility_cost(nf, self.R)
                self.facility = nf
                continue
            if (self.blocked() and self.coins >= train_cost(self.train_lv)
                    and self.train_lv < TRAIN_LV_PER_TIER * (self.facility + 1) + int(TRAIN_LV_PER_REBIRTH * self.R)):
                self.coins -= train_cost(self.train_lv)
                self.train_lv += 1
                self.mark("첫 러닝머신 강화")
                continue
            if self.facility >= 1 and self.slot_up < len(SLOT_UPGRADES):
                add, cost = SLOT_UPGRADES[self.slot_up]
                if self.coins >= cost * mult(self.R):
                    self.coins -= cost * mult(self.R)
                    self.extra_slots = add
                    self.slot_up += 1
                    continue
            return

    def rebirth(self):
        self.cyc["end"] = self.t
        self.cycles.append(self.cyc)
        self.prev_req = req_facility(self.R)
        self.R += 1
        self.mark(f"리버스 {self.R}회")
        self.new_cycle()


CPS = [5 / 60, 15 / 60, 0.5, 1, 3, 10, 30, 100, 200, 300, 500]


def run(seed):
    p = Player(seed)
    snaps = {}
    i = 0
    while p.t < HOURS * 3600:
        p.step()
        while i < len(CPS) and p.t >= CPS[i] * 3600:
            snaps[CPS[i]] = (p.R, p.facility, p.best(), p.income(), p.agility, p.train_time, p.trip_time)
            i += 1
    return p, snaps


def fmt_t(sec):
    if sec is None:
        return "도달 못 함"
    if sec < 3600:
        return f"{sec / 60:.1f}분"
    return f"{sec / 3600:.1f}시간"


def fmt(x):
    for u, v in (("e18", 1e18), ("Qa", 1e15), ("T", 1e12), ("B", 1e9), ("M", 1e6), ("K", 1e3)):
        if x >= v:
            return f"{x / v:.1f}{u}"
    return f"{x:.0f}"


def med(xs):
    xs = [x for x in xs if x is not None]
    return statistics.median(xs) if xs else None


def main():
    runs = [run(s) for s in range(SEEDS)]
    print(f"모드={MODE}  속도경험치={'ON' if SPEED_XP else 'OFF'}  시드={SEEDS}  시간={HOURS:g}h  (중앙값)\n")
    print("[이정표]")
    keys = ["첫 원숭이", "첫 러닝머신 강화", "첫 늪 원숭이", "늪 시설(무료)", "첫 희귀 이상",
            "리버스 1회", "리버스 2회", "리버스 5회", "리버스 10회", "리버스 20회", "리버스 30회",
            "리버스 40회", "리버스 50회", "리버스 60회", "리버스 80회", "리버스 100회"]
    for k in keys:
        vals = [p.events.get(k) for p, _ in runs]
        hit = sum(v is not None for v in vals)
        if hit == 0:
            print(f"  {k:<12} {HOURS:g}시간 안에 도달 못 함")
        else:
            print(f"  {k:<12} {fmt_t(med(vals)):>10}  ({hit}/{SEEDS} 시드 도달)")
    print("\n[시간 비율: 러닝머신 훈련 / 원숭이 탐험]  (구간별)")
    prev = {}
    for cp in CPS:
        rows = [(s[cp][5], s[cp][6]) for _, s in runs if cp in s]
        if len(rows) < SEEDS // 2:
            continue
        lo = prev.get("cp", 0)
        tr = [r[0] - prev.get(i, (0, 0))[0] for i, r in enumerate(rows)]
        ex = [r[1] - prev.get(i, (0, 0))[1] for i, r in enumerate(rows)]
        share = med(a / (a + b) if a + b else 0 for a, b in zip(tr, ex))
        lab = f"{cp * 60:.0f}분" if cp < 1 else f"{cp:g}시간"
        print(f"  ~{lab:>6}: 훈련 {share * 100:4.0f}%  탐험 {(1 - share) * 100:4.0f}%")
        prev = {i: r for i, r in enumerate(rows)}
        prev["cp"] = cp
    print("\n[시점별 상태]")
    print("  시점    리버스  시설  주력 서식지       수익/초    민첩")
    for cp in CPS:
        rows = [s[cp] for _, s in runs if cp in s]
        if len(rows) < SEEDS // 2:
            continue
        lab = f"{cp * 60:.0f}분" if cp < 1 else f"{cp:g}시간"
        print(f"  {lab:>6} {med(r[0] for r in rows):>6.0f} {med(r[1] for r in rows):>5.0f}  "
              f"{BIOMES[int(med(r[2] for r in rows))][0]:<14} {fmt(med(r[3] for r in rows)):>8} {fmt(med(r[4] for r in rows)):>8}")
    print("\n[리버스 회차 분해] 재성장=이전 조건 단계 회복 / 최전선=이번 조건 단계 도달 / 저축=조건 도달 후 비용 모으기")
    for lo, hi in ((1, 3), (4, 10), (11, 25), (26, 40), (41, 100)):
        rec, front, save, total = [], [], [], []
        for p, _ in runs:
            for c in p.cycles:
                if lo <= c["R"] <= hi and c["recovered"] and c["reached"]:
                    total.append(c["end"] - c["start"])
                    rec.append(c["recovered"] - c["start"])
                    front.append(c["reached"] - c["recovered"])
                    save.append(c["end"] - c["reached"])
        if total:
            print(f"  R{lo:>2}~{hi:<3}: 회차 {fmt_t(med(total)):>8} = 재성장 {fmt_t(med(rec)):>8} + 최전선 "
                  f"{fmt_t(med(front)):>8} + 저축 {fmt_t(med(save)):>8}  (n={len(total)})")


if __name__ == "__main__":
    main()
