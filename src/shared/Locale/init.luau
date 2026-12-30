--!strict
-- Text lookup. German for German clients, English for everyone else.

local LocalizationService = game:GetService("LocalizationService")

local texts: { [string]: string } = if string.sub(LocalizationService.RobloxLocaleId, 1, 2) == "de"
	then require(script.de)
	else require(script.en)

local Locale = {}

function Locale.get(key: string, ...: any): string
	local text = texts[key] or key
	return if select("#", ...) > 0 then string.format(text, ...) else text
end

return Locale
