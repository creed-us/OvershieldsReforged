local _, ns = ...

--- The shield amount as a number on the unit frame.

local Amount = {}
ns.Amount = Amount

local L = ns.L

local EXAMPLE = 58390

-- The amount may be secret. These functions of the game accept it, and the result can be passed on to a text.
local FORMATTERS = {
	short = AbbreviateNumbers,
	auto = AbbreviateLargeNumbers, -- only shortens numbers from 100,000 on
	full = BreakUpLargeNumbers,
}

--- How the amount is written: { [saved value] = name }.
Amount.FORMATS = {
	short = L.AMOUNT_SHORT:format(AbbreviateNumbers(EXAMPLE)),
	auto = L.AMOUNT_AUTO,
	full = L.AMOUNT_FULL:format(BreakUpLargeNumbers(EXAMPLE)),
}
Amount.FORMAT_ORDER = { "short", "auto", "full" }

--- Where the amount is: { [saved value] = name }.
Amount.POSITIONS = {
	TOPLEFT = L.TOP_LEFT,
	TOP = L.TOP,
	TOPRIGHT = L.TOP_RIGHT,
	LEFT = L.LEFT,
	CENTER = L.CENTER,
	RIGHT = L.RIGHT,
	BOTTOMLEFT = L.BOTTOM_LEFT,
	BOTTOM = L.BOTTOM,
	BOTTOMRIGHT = L.BOTTOM_RIGHT,
}
Amount.POSITION_ORDER =
	{ "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }

function Amount.Format(amount, format)
	return FORMATTERS[format](amount)
end

--- Puts a text at a position on a health bar. On the right side, it leaves space for the glow.
function Amount.Place(text, healthBar, position)
	local x = position:find("LEFT") and 3 or position:find("RIGHT") and -9 or 0
	local y = position:find("TOP") and -3 or position:find("BOTTOM") and 3 or 0
	text:ClearAllPoints()
	text:SetPoint(position, healthBar, position, x, y)
end
