local _, ns = ...

--- The saved settings.
--
-- OvershieldsReforgedDB has this structure, which older versions created with the library AceDB:
--   profiles = { [name] = settings }
--   profileKeys = { ["Character - Realm"] = the name of the profile that this character uses }
--   window = settings of the options window
-- AceDB left out every value that was the same as the default, even inside a color.

local Settings = {}
ns.Settings = Settings

local DEFAULT_PROFILE = "Default"

--- The settings of the profile in use. Every default is filled in.
Settings.profile = nil
--- The settings of the options window.
Settings.window = nil

local character
local listeners = {}

local function Notify(key)
	for _, listener in ipairs(listeners) do
		listener(key)
	end
end

--- Adds what is missing in `settings`, and replaces values of the wrong type. Textures can be names or numbers.
local function FillIn(settings, defaults)
	for key, default in pairs(defaults) do
		if type(default) == "table" then
			if type(settings[key]) ~= "table" then
				settings[key] = {}
			end
			FillIn(settings[key], default)
		elseif settings[key] == nil or type(default) ~= "string" and type(settings[key]) ~= type(default) then
			settings[key] = default
		end
	end
	return settings
end

-- What the settings with a fixed choice can be.
local CHOICES = {
	anchorModeShielded = ns.Textures.POSITIONS,
	anchorModeOvershielded = ns.Textures.POSITIONS,
	amountFormat = ns.Amount.FORMATS,
	amountPosition = ns.Amount.POSITIONS,
}

--- Replaces choices and glows that don't exist.
local function Repair(profile)
	for key, default in pairs(ns.Defaults) do
		local value, isValid = profile[key], true
		if CHOICES[key] then
			isValid = CHOICES[key][value]
		elseif key:find("BlendMode$") then
			isValid = ns.Textures.BLENDS[value]
		elseif key == "overAbsorbGlowTexture" then
			isValid = ns.Textures.Exists(value)
		end
		if not isValid then
			profile[key] = default
		end
	end
end

local function Activate(name)
	local profiles = OvershieldsReforgedDB.profiles
	OvershieldsReforgedDB.profileKeys[character] = name
	profiles[name] = FillIn(profiles[name] or {}, ns.Defaults)
	Settings.profile = profiles[name]
	Repair(Settings.profile)
end

--- Reads the saved settings. They are available from the addon's ADDON_LOADED event on.
function Settings.Load()
	character = UnitName("player") .. " - " .. GetRealmName()
	OvershieldsReforgedDB = OvershieldsReforgedDB or {}
	local saved = OvershieldsReforgedDB
	saved.profiles = saved.profiles or {}
	saved.profileKeys = saved.profileKeys or {}
	saved.window = FillIn(saved.window or {}, ns.WindowDefaults)
	Settings.window = saved.window
	Activate(saved.profileKeys[character] or DEFAULT_PROFILE)
end

--- Calls `listener` after every change of the profile in use, with the key that changed, or nil if several may have.
function Settings.OnChange(listener)
	listeners[#listeners + 1] = listener
end

function Settings.Set(key, value)
	Settings.profile[key] = value
	Notify(key)
end

--- Restores the defaults for how shields look and where they are. The frames that they are shown on stay the same.
function Settings.ResetLook()
	local profile = Settings.profile
	local look = CopyTable(ns.Defaults)
	look.enableParty, look.enableRaid, look.enablePets = profile.enableParty, profile.enableRaid, profile.enablePets
	for key, value in pairs(look) do
		profile[key] = value
	end
	Notify()
end

--- Deletes all profiles of all characters.
function Settings.ResetAll()
	wipe(OvershieldsReforgedDB.profiles)
	wipe(OvershieldsReforgedDB.profileKeys)
	Activate(DEFAULT_PROFILE)
	Notify()
end

-------------------------------------------------------------------------------
-- Profiles
-------------------------------------------------------------------------------

function Settings.ProfileName()
	return OvershieldsReforgedDB.profileKeys[character]
end

--- Returns the names of all profiles in alphabetical order.
function Settings.ProfileNames()
	local names = {}
	for name in pairs(OvershieldsReforgedDB.profiles) do
		names[#names + 1] = name
	end
	table.sort(names)
	return names
end

--- Switches this character to a profile. Creates it with the default settings if it doesn't exist.
function Settings.UseProfile(name)
	Activate(name)
	Notify()
end

--- Creates a profile with the current settings and switches to it. Returns false if the name is empty or taken.
function Settings.CreateProfile(name)
	name = strtrim(name)
	if name == "" or OvershieldsReforgedDB.profiles[name] then
		return false
	end
	OvershieldsReforgedDB.profiles[name] = CopyTable(Settings.profile)
	Settings.UseProfile(name)
	return true
end

--- Replaces the settings of the profile in use with those of another one.
function Settings.CopyProfile(name)
	OvershieldsReforgedDB.profiles[Settings.ProfileName()] = CopyTable(OvershieldsReforgedDB.profiles[name])
	Settings.UseProfile(Settings.ProfileName())
end

--- Deletes a profile that this character doesn't use. Characters that used it get the default profile.
function Settings.DeleteProfile(name)
	if name == Settings.ProfileName() then
		return
	end
	OvershieldsReforgedDB.profiles[name] = nil
	for owner, used in pairs(OvershieldsReforgedDB.profileKeys) do
		if used == name then
			OvershieldsReforgedDB.profileKeys[owner] = nil
		end
	end
end
