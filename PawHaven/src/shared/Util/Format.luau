--!strict
local Format = {}

-- 1234567 -> "1.234.567"
function Format.Number(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
	return if n <= -1 then "-" .. out else out
end

-- 1234567 -> "1,2 Mio."
function Format.Short(n: number): string
	if n >= 1e9 then
		return (string.format("%.1f Mrd.", n / 1e9):gsub("%.", ",", 1))
	elseif n >= 1e6 then
		return (string.format("%.1f Mio.", n / 1e6):gsub("%.", ",", 1))
	end
	return Format.Number(n)
end

-- 3725 -> "1:02:05", 65 -> "1:05"
function Format.Time(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h, m = s // 3600, (s % 3600) // 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s % 60)
	end
	return string.format("%d:%02d", m, s % 60)
end

return Format
