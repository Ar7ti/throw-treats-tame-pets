--!strict
-- Number formatting for the HUD: 950 -> "950", 12345 -> "12.3K", 4.5e6 -> "4.5M"; Commas / Xp keep every digit. Pure.

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

function Format.Short(value: number): string
	local sign = if value < 0 then "-" else ""
	local n = math.abs(value)
	if n < 1000 then
		return sign .. tostring(math.floor(n))
	end
	local index = 1
	while n >= 1000 and index < #SUFFIXES do
		n /= 1000
		index += 1
	end
	local text = if n >= 100 then string.format("%d", math.floor(n)) else string.format("%.1f", math.floor(n * 10) / 10)
	text = string.gsub(text, "%.0$", "")
	return sign .. text .. SUFFIXES[index]
end

-- A whole number with thousands separators: 28649 -> "28,649".
function Format.Commas(value: number): string
	local sign = if value < 0 then "-" else ""
	local digits = string.format("%d", math.floor(math.abs(value)))
	local out = string.reverse(string.gsub(string.reverse(digits), "(%d%d%d)", "%1,"))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return sign .. out
end

-- XP on the HUD: every digit while it fits ("7,223", "28,649"), short above a million ("4.2M").
function Format.Xp(value: number): string
	if math.abs(value) < 1e6 then
		return Format.Commas(value)
	end
	return Format.Short(value)
end

function Format.Cash(value: number): string
	return "$" .. Format.Short(value)
end

return Format
