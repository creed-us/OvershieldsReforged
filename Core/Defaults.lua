local _, ns = ...

--- What a new profile contains. The keys are from older versions of the addon, so that players keep their
-- settings. "absorb" is the shield's bar, "overlay" its pattern. The keys that start with "overAbsorb" are used
-- while health and shield together exceed the maximum health.

--- Stands for no texture, in place of a pattern or the glow.
ns.NONE = "none"

local FILL = "Interface\\RaidFrame\\Shield-Fill"
local STRIPES = "Interface\\RaidFrame\\Shield-Overlay"
local GLOW = "Interface\\RaidFrame\\Shield-Overshield"

ns.Defaults = {
	enableParty = true,
	enableRaid = true,
	enablePets = false,

	absorbColor = { r = 1, g = 1, b = 1, a = 0.75 },
	absorbTexture = FILL,
	absorbBlendMode = "ADD",
	overlayColor = { r = 1, g = 1, b = 1, a = 0.5 },
	overlayTexture = STRIPES,
	overlayBlendMode = "BLEND",
	anchorModeShielded = "health_right",

	overAbsorbColor = { r = 1, g = 1, b = 1, a = 0.75 },
	overAbsorbTexture = FILL,
	overAbsorbBlendMode = "ADD",
	overAbsorbOverlayColor = { r = 1, g = 1, b = 1, a = 0.5 },
	overAbsorbOverlayTexture = STRIPES,
	overAbsorbOverlayBlendMode = "BLEND",
	anchorModeOvershielded = "frame_right",
	overAbsorbGlowColor = { r = 1, g = 1, b = 1, a = 1 },
	overAbsorbGlowTexture = GLOW,
	overAbsorbGlowBlendMode = "ADD",

	sameLook = false, -- overshields look like other shields, except for the position and the glow
	showAmount = false,
	amountFormat = "short",
	amountPosition = "RIGHT",
}

--- What the options window starts with. These settings are shared by all characters.
ns.WindowDefaults = {
	look = "retail",
	size = 100, -- percent
	rememberPosition = false,
	lockPosition = false,
}
