-- 플레이어별 요청 빈도 제한
local RateLimit = {}
RateLimit.__index = RateLimit

function RateLimit.new(interval: number)
	local self = setmetatable({}, RateLimit)
	self.interval = interval
	self.last = setmetatable({}, { __mode = "k" }) -- 나간 플레이어는 자동 정리
	return self
end

function RateLimit:allow(player: Player): boolean
	local now = os.clock()
	local last = self.last[player]
	if last and now - last < self.interval then
		return false
	end
	self.last[player] = now
	return true
end

return RateLimit
