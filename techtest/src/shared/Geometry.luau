-- 세계수 시험 맵의 좌표 데이터. 서버(맵 생성)와 클라이언트(등반 경로)가 같은 값을 쓴다.
-- 각도 기준: 0° = +X, 90° = +Z (위에서 보아 시계 방향과 무관하게 cos/sin 그대로)
local Config = require(script.Parent.WTConfig)

local Geometry = {}

function Geometry.polar(angleDeg: number, r: number, y: number): Vector3
	local a = math.rad(angleDeg)
	return Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
end

function Geometry.angleOf(pos: Vector3): number
	return math.deg(math.atan2(pos.Z, pos.X))
end

function Geometry.flatDist(pos: Vector3): number
	return Vector3.new(pos.X, 0, pos.Z).Magnitude
end

-- 기지 i의 각도와 중심
function Geometry.baseAngle(i: number): number
	return (i - 1) * 360 / Config.BaseSockets
end

function Geometry.baseCenter(i: number): Vector3
	return Geometry.polar(Geometry.baseAngle(i), Config.BaseRadius, 0)
end

-- 기지 사이 뿌리 각도 (기지 각도 + 반 칸)
function Geometry.rootAngle(k: number): number
	return Geometry.baseAngle(k) + 180 / Config.BaseSockets
end

-- 새싹 가지: 각도가 어느 새싹 가지 범위 안인가
local function angleDiff(a: number, b: number): number
	return math.abs((a - b + 180) % 360 - 180)
end

function Geometry.sproutAt(angleDeg: number): number?
	for i, a in Config.Sprout.Angles do
		if angleDiff(angleDeg, a) <= Config.Sprout.Span / 2 then
			return i
		end
	end
	return nil
end

-- 발이 새싹 가지 위에 있나 (pos = 몸 중심, feetOff = 몸 중심 → 발)
function Geometry.onSprout(pos: Vector3, feetOff: number): boolean
	local S = Config.Sprout
	local r = Geometry.flatDist(pos)
	return math.abs(pos.Y - feetOff - S.Y) < 2 and r <= S.Outer + 1 and Geometry.sproutAt(Geometry.angleOf(pos)) ~= nil
end

function Geometry.floorName(id: number): string
	if id == 0 then
		return Config.Sprout.Name
	end
	return Config.Floors[id].Name
end

-- 덩굴: { top, bottom }
Geometry.Vines = {}
do
	local F1, F2 = Config.Floors[1], Config.Floors[2]
	-- 덩굴은 발판 가장자리 바깥에 늘어져야 잡을 수 있다
	for _, a in { 0, 180 } do
		local p = Geometry.polar(a, F1.BranchOuter + 2.5, 0)
		table.insert(Geometry.Vines, {
			top = p + Vector3.new(0, F1.Y, 0),
			bottom = p,
			mount = -Geometry.polar(a, 1, 0), -- 위 끝에서 발판으로 올라서는 방향
			name = "1층→지상",
		})
	end
	for _, a in F2.BranchAngles do
		-- 2층 가지 옆면 바깥, 1층 원형 발판 위로 떨어지는 위치 (반경 약 134)
		local p = Geometry.polar(a, 133, 0) + Geometry.polar(a + 90, F2.BranchWidth / 2 + 2.5, 0)
		table.insert(Geometry.Vines, {
			top = p + Vector3.new(0, F2.Y, 0),
			bottom = p + Vector3.new(0, F1.Y, 0),
			mount = -Geometry.polar(a + 90, 1, 0),
			name = "2층→1층",
		})
	end
end

-- 미끄럼틀: 기둥을 감고 내려가는 나선. points와 누적 거리
local function makeSlide(startAngle: number, r0: number, r1: number, startY: number, turns: number, name: string)
	local pts = {}
	local steps = math.max(8, math.floor(turns * 90))
	for i = 0, steps do
		local k = i / steps
		local a = startAngle - turns * 360 * k
		local y = startY + (1.5 - startY) * k
		table.insert(pts, Geometry.polar(a, r0 + (r1 - r0) * k, y))
	end
	-- 출구: 바깥쪽으로 평평하게 12스터드
	local last = pts[#pts]
	local outward = Vector3.new(last.X, 0, last.Z).Unit
	table.insert(pts, last + outward * 12)
	local cum = { 0 }
	for i = 2, #pts do
		cum[i] = cum[i - 1] + (pts[i] - pts[i - 1]).Magnitude
	end
	return { points = pts, cum = cum, length = cum[#cum], name = name }
end

Geometry.Slides = {}
do
	local F1, F2 = Config.Floors[1], Config.Floors[2]
	for _, a in { 90, 270 } do
		table.insert(Geometry.Slides, makeSlide(a, 234, 238, F1.Y + 0.5, 0.30, "1층 미끄럼틀"))
	end
	for _, a in { 135, 315 } do
		table.insert(Geometry.Slides, makeSlide(a, 234, 255, F2.Y + 0.5, 0.55, "2층 미끄럼틀"))
	end
	-- 새싹 가지 끝에서 짧게 감아 내려오는 미끄럼틀
	for _, a in Config.Sprout.Angles do
		table.insert(Geometry.Slides, makeSlide(a, Config.Sprout.Outer + 2, Config.Sprout.Outer + 8, Config.Sprout.Y + 0.5, 0.15, "새싹 미끄럼틀"))
	end
end

-- 경로 위 s 지점의 위치와 진행 방향
function Geometry.sampleSlide(slide, s: number): (Vector3, Vector3)
	local pts, cum = slide.points, slide.cum
	s = math.clamp(s, 0, slide.length)
	for i = 2, #pts do
		if cum[i] >= s then
			local seg = cum[i] - cum[i - 1]
			local k = if seg > 0 then (s - cum[i - 1]) / seg else 0
			local dir = (pts[i] - pts[i - 1])
			return pts[i - 1]:Lerp(pts[i], k), if dir.Magnitude > 0 then dir.Unit else Vector3.zAxis
		end
	end
	local n = #pts
	return pts[n], (pts[n] - pts[n - 1]).Unit
end

-- 잎 그물 (가지 아래, 실수로 떨어질 때 받아 줌)
Geometry.Nets = {}
do
	local F1, F2 = Config.Floors[1], Config.Floors[2]
	for _, a in F1.BranchAngles do
		table.insert(Geometry.Nets, { angle = a, y = 40, r0 = 152, r1 = 205, width = 30 })
	end
	for _, a in F2.BranchAngles do
		table.insert(Geometry.Nets, { angle = a, y = 125, r0 = 140, r1 = 215, width = 28 })
	end
end

-- 원숭이 생성 지점
Geometry.MonkeySpawns = {}
do
	for _, f in Config.Floors do
		local list = {}
		for _, a in f.BranchAngles do
			for _, r in { 165, 205 } do
				-- 가지 중심선에서 옆으로 6스터드 (각도로 벌리면 가지 밖으로 나간다)
				table.insert(list, Geometry.polar(a, r, f.Y) + Geometry.polar(a + 90, if r == 165 then 6 else -6, 0))
			end
		end
		Geometry.MonkeySpawns[f.Id] = list
	end
	-- 0 = 새싹 가지
	local list = {}
	for _, a in Config.Sprout.Angles do
		for _, off in { -9, 9 } do
			table.insert(list, Geometry.polar(a + off, 112, Config.Sprout.Y))
		end
	end
	Geometry.MonkeySpawns[0] = list
end

-- 위치가 어느 층 발판 위인가 (0 = 지상, nil = 공중/등반 중)
function Geometry.floorAt(pos: Vector3): number?
	if pos.Y < Config.GroundMaxY then
		return 0
	end
	for _, f in Config.Floors do
		if math.abs(pos.Y - (f.Y + 3)) < 6 then
			return f.Id
		end
	end
	return nil
end

-- 기둥 위 등반 위치 (각도, 높이) → 몸 중심 CFrame (기둥을 바라봄)
function Geometry.trunkClimbCFrame(angleDeg: number, y: number): CFrame
	local r = Config.TrunkRadius + Config.Climb.SurfaceOffset
	local pos = Geometry.polar(angleDeg, r, y)
	return CFrame.lookAt(pos, Vector3.new(0, y, 0))
end

return Geometry
