--!strict
-- Emergency number shown to each player, based on their country.
-- 112 works across the EU and is redirected in many other countries, so it is the default.
-- Add more countries as needed (ISO 3166-1 alpha-2 codes).

local NUMBERS: { [string]: string } = {
	US = "911",
	CA = "911",
	MX = "911",
	PH = "911",
	GB = "999",
	AU = "000",
	NZ = "111",
	JP = "119",
	KR = "119",
	CN = "119",
	TW = "119",
	BR = "193",
	IN = "112",
}

local DEFAULT = "112"

local LocalizationService = game:GetService("LocalizationService")

local module = {}

function module.ForPlayer(player: Player): string
	local ok, region = pcall(function()
		return LocalizationService:GetCountryRegionForPlayerAsync(player)
	end)
	if ok and typeof(region) == "string" then
		return NUMBERS[string.upper(region)] or DEFAULT
	end
	return DEFAULT
end

return module
