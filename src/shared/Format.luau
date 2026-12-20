-- 큰 숫자를 짧게 표시한다. 1234 → 1.2K
local Format = {}

local UNITS = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

function Format.num(n: number): string
	if n ~= n then
		return "0"
	end
	if n < 1000 then
		if n < 10 and n ~= math.floor(n) then
			return string.format("%.1f", n)
		end
		return tostring(math.floor(n))
	end
	local i = 0
	while n >= 1000 and i < #UNITS do
		n /= 1000
		i += 1
	end
	if n >= 100 then
		return string.format("%d%s", math.floor(n), UNITS[i])
	end
	return string.format("%.1f%s", n, UNITS[i])
end

function Format.kg(weight: number, baseKg: number): string
	return string.format("%.1fkg", weight * baseKg)
end

return Format
