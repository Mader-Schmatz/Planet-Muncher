--!strict
-- Short texts for large numbers and sizes. No Roblox APIs.

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T" }

-- Rounds down, so a price never looks affordable too early.
local function short(value: number, decimalMark: string): string
	if value >= 100 or value == math.floor(value) then
		return string.format("%d", math.floor(value))
	end
	local text = string.format("%.1f", math.floor(value * 10 + 1e-6) / 10)
	return (string.gsub(string.gsub(text, "%.0$", ""), "%.", decimalMark))
end

function Format.number(value: number, decimalMark: string): string
	local index = 1
	if value < 1000 then
		return string.format("%d", math.floor(value))
	end
	while value >= 1000 and index < #SUFFIXES do
		value /= 1000
		index += 1
	end
	return short(value, decimalMark) .. SUFFIXES[index]
end

function Format.size(metres: number, decimalMark: string): string
	if metres < 1 then
		return short(metres * 100, decimalMark) .. " cm"
	elseif metres < 1000 then
		return short(metres, decimalMark) .. " m"
	end
	return short(metres / 1000, decimalMark) .. " km"
end

return Format
