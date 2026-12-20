"""원숭이 훔치기 경제 시뮬레이션 (기획 검토용, 게임 코드 아님)

모든 수치는 [테스트 가정]이다. 실제 플레이 데이터로 다시 맞춘다.
실행: python3 tools/econ_sim.py            (기본: 서식지 시설 상한 ON)
      python3 tools/econ_sim.py --no-gate  (비교: 상한 OFF)
"""
import math
import random
import statistics
import sys

# ---------------------------------------------------------------- 서식지
# (이름, 기본수익/s, 민첩 조건, 리버스 조건, 거리(스터드), 내부 체류(초))
BIOMES = [
    ("바나나 숲", 1.0, 0, 0, 120, 20),
    ("맹그로브 늪", 25.0, 500, 0, 220, 22),
    ("사막 유적", 625.0, 8e3, 0, 340, 25),
    ("설산 온천", 1.5625e4, 1.5e5, 0, 480, 28),
    ("화산섬", 3.90625e5, 3e6, 1, 640, 30),
    ("구름 사원", 9.765625e6, 1e8, 3, 820, 32),
    ("달 바나나 기지", 2.44140625e8, 5e9, 6, 1020, 35),
]
AWAKENED = [  # 각성 서식지: 기존 맵 재사용 + 수호자 강화
    ("각성 숲", 10, 2e10), ("각성 늪", 15, 8e10), ("각성 사막", 22, 3e11),
    ("각성 설산", 32, 1e12), ("각성 화산", 45, 4e12), ("각성 구름", 62, 1.5e13),
    ("각성 달", 80, 6e13),
]
for i, (name, rreq, areq) in enumerate(AWAKENED):
    base = BIOMES[6][1] * 25 ** (i + 1)
    BIOMES.append((name, base, areq, rreq, BIOMES[i][4], BIOMES[i][5] + 5))

# ---------------------------------------------------------------- 원숭이
RARITY = [(0.60, 1), (0.25, 3), (0.10, 8), (0.045, 25), (0.005, 80)]
MUTATION = [(0.001, 5), (0.005, 3), (0.015, 2), (0.05, 1.5)]  # 나머지 = ×1
WEIGHT_SIGMA = 0.99  # 로그정규, 중앙값 1, ×10 이상 약 1%
WEIGHT_MIN, WEIGHT_MAX = 0.5, 30.0

# ---------------------------------------------------------------- 성장
PLAY_SLOTS_BASE, PROTECT_SLOTS, PROTECT_RATE = 8, 2, 0.70
PLAY_SLOT_MAX = 12            # 코인 업그레이드 상한 (리버스 마일스톤으로 추가)
STORAGE = 20
TRAIN_GAIN0, TRAIN_GROWTH = 3.0, 1.30      # 민첩/초 = 3 × 1.30^L
TRAIN_COST0, TRAIN_COST_GROWTH = 20.0, 1.42
FACILITY_K = 12000.0          # 시설 b 비용 = K × 기본수익_b × 수익배율^FACILITY_EXP
REBIRTH_COST_K = 3.0e5         # 리버스 비용 = K × 기본수익(요구 서식지) × 수익배율 × G^R
REBIRTH_INCOME = 0.5          # 수익 배율 = 1 + 0.5 R (합산)
REBIRTH_TRAIN = 0.30          # 훈련 배율 = 1 + 0.30 R
KEEP_GAP = 3                  # 리버스 시 (최고 해금 서식지 - 3) 이하 시설은 유지
FACILITY_EXP = 1.75          # 시설 비용 × 수익배율^1.75
COST_GROWTH = float(next((a.split("=")[1] for a in sys.argv if a.startswith("--g=")), 1.2))
# 모든 코인 비용(시설, 훈련, 리버스)에 COST_GROWTH^R 를 곱한다
OFFLINE = False


def speed(agility):
    """표시 민첩 → 실제 이동속도 (스터드/초). [테스트 가정]"""
    return min(92.0, 16.0 + 5.5 * math.log10(1.0 + agility))


def guardian_speed(b):
    return max(14.0, 0.97 * speed(BIOMES[b][2]))


def success_p(agility, b):
    diff = speed(agility) - guardian_speed(b)
    return 0.97 / (1.0 + math.exp(-diff / 1.2))


def trip_seconds(agility, b):
    _, _, _, _, dist, inside = BIOMES[b]
    return 2 * dist / speed(agility) + inside + 5


def income_mult(R):
    return 1.0 + REBIRTH_INCOME * R


def top_unlocked(R):
    top = 0
    for b, row in enumerate(BIOMES):
        if R >= row[3]:
            top = b
    return top


def rebirth_req_facility(R):  # R회차 → R+1 에 필요한 시설 단계
    return max(3, top_unlocked(R))


def kept_facility(R):
    return max(0, top_unlocked(R) - KEEP_GAP)


LATE_GROWTH, LATE_FROM = 1.08, 30  # 30회 이후 비용 증가율 완화


def growth(R):
    return COST_GROWTH ** min(R, LATE_FROM) * LATE_GROWTH ** max(0, R - LATE_FROM)


def rebirth_cost(R):
    return REBIRTH_COST_K * BIOMES[rebirth_req_facility(R)][1] * income_mult(R) * growth(R)


EARLY_DISCOUNT = {1: 0.15, 2: 0.4}  # 첫 30분 체감 개선용 늪·사막 시설 할인


def facility_cost(b, R):
    return FACILITY_K * BIOMES[b][1] * income_mult(R) ** FACILITY_EXP * EARLY_DISCOUNT.get(b, 1.0)


def train_cost(L, R):
    return TRAIN_COST0 * TRAIN_COST_GROWTH ** L


def roll_monkey(rng, b):
    x = rng.random()
    acc = 0
    r = 1
    for p, m in RARITY:
        acc += p
        if x < acc:
            r = m
            break
    w = min(WEIGHT_MAX, max(WEIGHT_MIN, math.exp(rng.gauss(0, WEIGHT_SIGMA))))
    mu = 1.0
    y = rng.random()
    acc = 0
    for p, m in MUTATION:
        acc += p
        if y < acc:
            mu = m
            break
    return (b, r * w * mu)


class Player:
    def __init__(self, rng, gate=True):
        self.rng = rng
        self.gate = gate
        self.t = 0.0
        self.R = 0
        self.monkeys = []  # (biome, quality)
        self.reset_run()
        self.log = []
        self.cycle_start = 0.0
        self.prev_max_facility = 0
        self.recover_times = []

    def reset_run(self):
        self.coins = 0.0
        self.agility = 0.0
        self.train_lv = 0
        self.facility = kept_facility(self.R)  # 0 = 숲 시설(기본 제공)
        self.agility = BIOMES[self.facility][2] * 1.2 if self.facility else 0.0
        self.play_slots = PLAY_SLOTS_BASE + min(8, self.R // 5)
        self.slot_upgrades = 0
        self.recovered = False

    # 생산 원숭이 = 상위 (일반 놀이터 + 보호 구역)
    def eff(self, m):
        b, q = m
        tier = min(b, self.facility) if self.gate else b
        return BIOMES[tier][1] * q

    def income(self):
        vals = sorted((self.eff(m) for m in self.monkeys), reverse=True)
        prot = vals[:PROTECT_SLOTS]
        play = vals[PROTECT_SLOTS:PROTECT_SLOTS + self.play_slots]
        return (sum(prot) * PROTECT_RATE + sum(play)) * income_mult(self.R)

    def add_monkey(self, m):
        self.monkeys.append(m)
        cap = PROTECT_SLOTS + self.play_slots + STORAGE
        if len(self.monkeys) > cap:
            self.monkeys.sort(key=lambda x: BIOMES[x[0]][1] * x[1], reverse=True)
            del self.monkeys[cap:]

    def unlocked(self, b):
        return self.R >= BIOMES[b][3]

    def best_biome(self):
        best = 0
        for b in range(len(BIOMES)):
            if not self.unlocked(b):
                break
            if self.gate and b > self.facility + 1:
                break
            if success_p(self.agility, b) >= 0.55:
                best = b
        return best

    def train_gain(self):
        return TRAIN_GAIN0 * TRAIN_GROWTH ** self.train_lv * (1 + REBIRTH_TRAIN * self.R)

    def blocked_by_agility(self):
        nb = self.best_biome() + 1
        return (nb < len(BIOMES) and self.unlocked(nb)
                and (not self.gate or nb <= self.facility + 1)
                and success_p(self.agility, nb) < 0.55)

    def spend(self):
        bought = True
        while bought:
            bought = False
            if (self.coins >= rebirth_cost(self.R)
                    and self.facility >= rebirth_req_facility(self.R)):
                self.do_rebirth()
                return
            nf = self.facility + 1
            if nf < len(BIOMES) and self.unlocked(nf):
                cost = facility_cost(nf, self.R)
                if self.coins >= cost and any(b >= nf for b, _ in self.monkeys):
                    self.coins -= cost
                    self.facility = nf
                    bought = True
                    continue
            tc = train_cost(self.train_lv, self.R)
            if self.blocked_by_agility() and self.coins >= tc:
                self.coins -= tc
                self.train_lv += 1
                bought = True
                continue
            if self.play_slots < PLAY_SLOT_MAX + min(8, self.R // 5):
                sc = 500 * 30 ** self.slot_upgrades
                if self.coins >= sc:
                    self.coins -= sc
                    self.slot_upgrades += 1
                    self.play_slots += 1
                    bought = True

    def do_rebirth(self):
        self.log.append(("rebirth", self.R + 1, self.t))
        self.prev_max_facility = self.facility
        self.R += 1
        self.cycle_start = self.t
        self.reset_run()

    def step(self):
        """행동 1회: 원정 또는 훈련. 경과 시간 반환."""
        b = self.best_biome()
        if self.blocked_by_agility() and self.rng.random() < 0.5:
            dt = 60.0
            self.agility += self.train_gain() * dt
        else:
            dt = trip_seconds(self.agility, b)
            if self.rng.random() < success_p(self.agility, b):
                self.add_monkey(roll_monkey(self.rng, b))
            self.agility += self.train_gain() * 2  # 달리기 부수 효과
        self.coins += self.income() * dt
        self.t += dt
        if self.R > 0 and not self.recovered and self.facility >= self.prev_max_facility:
            self.recovered = True
            self.recover_times.append((self.R, self.t - self.cycle_start))
        self.spend()
        return dt


def run(seed, hours, gate=True):
    p = Player(random.Random(seed), gate)
    marks = {}
    checkpoints = [5 / 60, 0.25, 0.5, 1, 3, 10, 30, 100, 300]
    ci = 0
    while p.t < hours * 3600:
        p.step()
        while ci < len(checkpoints) and p.t >= checkpoints[ci] * 3600:
            marks[checkpoints[ci]] = (p.R, p.facility, p.best_biome(), p.income(), p.agility)
            ci += 1
    return p, marks


def fmt(x):
    for unit, v in (("Qa", 1e15), ("T", 1e12), ("B", 1e9), ("M", 1e6), ("K", 1e3)):
        if x >= v:
            return f"{x / v:.1f}{unit}"
    return f"{x:.0f}"


def main():
    gate = "--no-gate" not in sys.argv
    hours = int(next((a.split('=')[1] for a in sys.argv if a.startswith('--h=')), 300))
    seeds = range(20)
    runs = [run(s, hours, gate) for s in seeds]
    print(f"서식지 시설 상한: {'ON' if gate else 'OFF'}  /  시드 {len(seeds)}개 중앙값\n")
    print("시점     리버스  시설단계  주력서식지        수익/s      민첩")
    for cp in [5 / 60, 0.25, 0.5, 1, 3, 10, 30, 100, 300]:
        rows = [m[cp] for _, m in runs if cp in m]
        if not rows:
            continue
        R = statistics.median(r[0] for r in rows)
        F = statistics.median(r[1] for r in rows)
        B = int(statistics.median(r[2] for r in rows))
        inc = statistics.median(r[3] for r in rows)
        ag = statistics.median(r[4] for r in rows)
        label = f"{cp * 60:.0f}분" if cp < 1 else f"{cp:.0f}시간"
        print(f"{label:>6}  {R:>6.0f}  {F:>8.0f}  {BIOMES[B][0]:<14}  {fmt(inc):>8}  {fmt(ag):>8}")
    print("\n리버스 회차별 도달 시간(중앙값, 누적 시간)")
    by_r = {}
    for p, _ in runs:
        for _, r, t in p.log:
            by_r.setdefault(r, []).append(t / 3600)
    for r in sorted(by_r):
        if r in (1, 2, 3, 5, 10, 15, 20, 30, 40, 50, 60, 70, 80, 90, 100) and len(by_r[r]) >= 10:
            print(f"  {r:>3}회: {statistics.median(by_r[r]):7.1f}시간  (도달 시드 {len(by_r[r])}/20)")
    print("\n리버스 직후 이전 시설 단계 회복까지 걸린 시간 / 직전 회차 길이")
    ratios = []
    for p, _ in runs:
        prev_start = 0.0
        starts = {r: t for _, r, t in p.log}
        for R, rt in p.recover_times:
            if R in starts and (R - 1) in starts or R == 1:
                prev_len = starts[R] - (starts.get(R - 1, 0.0))
                if prev_len > 0:
                    ratios.append((R, rt / prev_len, rt / 60))
    for lo, hi in ((1, 3), (4, 10), (11, 30), (31, 100)):
        sel = [x for x in ratios if lo <= x[0] <= hi]
        if sel:
            print(f"  {lo:>2}~{hi:<3}회: 회복 {statistics.median(x[2] for x in sel):6.1f}분, "
                  f"직전 회차의 {statistics.median(x[1] for x in sel) * 100:5.1f}%")


if __name__ == "__main__":
    main()
