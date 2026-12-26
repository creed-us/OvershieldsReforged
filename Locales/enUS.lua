local _, ns = ...

--- Text shown to the player. A missing key returns its own name, so a typo is visible in game and doesn't raise an
-- error.
ns.L = setmetatable({
	TITLE = "Overshields Reforged",

	-- Window
	PROFILE = "Profile",
	SHIELD = "Shield",
	OVERSHIELD = "Overshield",
	BAR = "Bar",
	PATTERN = "Pattern",
	POSITION = "Position",
	GLOW = "Glow",
	SAME_LOOK = "Same Look for Both",
	SHOW_AMOUNT = "Shield Amount",
	SHOW_ON = "Show On",
	RAID = "Raid",
	GROUP = "Group",
	GROUP_TOOLTIP = "Works with raid-style group frames. You can turn them on in Edit Mode.",
	PETS = "Pets",
	RESET_LOOK = "Reset Look",
	NO_SHIELDS = 'No shields? Turn on "Display Incoming Heals" in the game\'s options for raid frames.',
	NONE = "None",
	OTHER = "Other",

	-- Preview
	PREVIEW_SHIELD = "Shielded",
	PREVIEW_OVERSHIELD = "Overshielded",
	PREVIEW_FULL = "Full Health",

	-- Shield amount
	AMOUNT_FORMAT = "Number Format",
	AMOUNT_SHORT = "Short (%s)",
	AMOUNT_AUTO = "Auto",
	AMOUNT_FULL = "Full (%s)",
	AMOUNT_POSITION = "Number Position",
	TOP_LEFT = "Top Left",
	TOP = "Top",
	TOP_RIGHT = "Top Right",
	LEFT = "Left",
	CENTER = "Center",
	RIGHT = "Right",
	BOTTOM_LEFT = "Bottom Left",
	BOTTOM = "Bottom",
	BOTTOM_RIGHT = "Bottom Right",

	-- Where a shield is drawn
	POSITION_AFTER_HEALTH = "After Health",
	POSITION_OVER_HEALTH = "Over Health",
	POSITION_LEFT = "From the Left",
	POSITION_RIGHT = "From the Right",

	-- How a texture is mixed with what is behind it
	BLENDING = "Blending",
	BLEND_NORMAL = "Normal",
	BLEND_BRIGHTEN = "Brighten",
	BLEND_DARKEN = "Darken",
	BLEND_HARD_EDGES = "Hard Edges",
	BLEND_SOLID = "Solid",
	BLENDING_SHIELD_BAR = "Shield Bar",
	BLENDING_SHIELD_PATTERN = "Shield Pattern",
	BLENDING_OVERSHIELD_BAR = "Overshield Bar",
	BLENDING_OVERSHIELD_PATTERN = "Overshield Pattern",
	BLENDING_GLOW = "Overshield Glow",

	-- Gear menu
	OPTIONS = "Options",
	WINDOW = "Window",
	WINDOW_LOOK = "Look",
	LOOK_retail = "Retail",
	LOOK_camelot = "Camelot",
	WINDOW_SIZE = "Size: %d%%",
	REMEMBER_POSITION = "Remember Position",
	LOCK_POSITION = "Lock Position",

	-- Profile menu
	NEW_PROFILE = "New Profile",
	COPY_FROM = "Copy From",
	DELETE_PROFILE = "Delete",
	NAME_PROFILE = "Name the new profile. It starts with your current settings.",
	CONFIRM_COPY = 'Replace the settings of "%s" with those of "%s"?',
	CONFIRM_DELETE = 'Delete the profile "%s"?',
	CONFIRM_RESET_LOOK = "Reset the look and position of shields in this profile?",
	CONFIRM_RESET_ALL = "Delete all Overshields Reforged profiles, for all characters?",

	-- The game's options
	OPEN_WINDOW = "Open Options",
	OPEN_WINDOW_TEXT = "The options have their own window. You can also open it with /osr.",

	-- Chat
	HELP = "/osr opens the options. /osr reset deletes all profiles.",
	SETTINGS_IMPORTED = "Your settings were carried over. You can delete the %s folder.",
}, {
	__index = function(_, key)
		return key
	end,
})
