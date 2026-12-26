---@diagnostic disable: lowercase-global
--- A simulated Retail client with the functions the addon uses.
--
-- client.New() resets the globals and returns the client's state. Specs change that state and fire events themselves.

local Widgets = require("widgets")

local M = {}

local ADDON_NAME = "OvershieldsReforged"
local TOC = ADDON_NAME .. ".toc"

--- Returns the files listed in a TOC, in order, with forward slashes.
function M.TocFiles(path)
	local files = {}
	for line in io.lines(path) do
		line = line:gsub("[\r\n]+$", "")
		if line ~= "" and not line:match("^#") then
			files[#files + 1] = (line:gsub("\\", "/"))
		end
	end
	return files
end

local function AddTables()
	wipe = function(t)
		for key in pairs(t) do
			t[key] = nil
		end
		return t
	end
	CopyTable = function(t)
		local copy = {}
		for key, value in pairs(t) do
			copy[key] = type(value) == "table" and CopyTable(value) or value
		end
		return copy
	end
	CreateFromMixins = function(...)
		local mixed = {}
		for _, mixin in ipairs({ ... }) do
			for key, value in pairs(mixin) do
				mixed[key] = value
			end
		end
		return mixed
	end
	strtrim = function(text)
		return (text:gsub("^%s+", ""):gsub("%s+$", ""))
	end
end

local function AddUserInterface(client)
	UIParent = Widgets.Create("Frame", nil, nil)
	UISpecialFrames = {}
	MenuStyle1Mixin = {}
	MinimalSliderWithSteppersMixin = {
		Label = { Left = 1, Right = 2, Top = 3, Min = 4, Max = 5 },
		Event = { OnValueChanged = "OnValueChanged" },
	}
	AnchorUtil = {
		CreateAnchor = function(point, relativeTo, relativePoint, x, y)
			return { point = point, relativeTo = relativeTo, relativePoint = relativePoint, x = x, y = y }
		end,
	}
	RAID_CLASS_COLORS = {
		WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
		HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
		WARLOCK = { r = 0.53, g = 0.53, b = 0.93 },
	}
	ACCEPT, CANCEL = "Accept", "Cancel"

	CreateFrame = function(...)
		local frame = Widgets.Create(...)
		table.insert(client.frames, frame)
		return frame
	end

	DEFAULT_CHAT_FRAME = {
		AddMessage = function(_, text)
			table.insert(client.chat, text)
		end,
	}

	GameTooltip = {
		SetOwner = function(self, owner)
			self.owner, self.lines = owner, {}
		end,
		SetText = function(self, text)
			self.lines = { text }
		end,
		AddLine = function(self, text)
			table.insert(self.lines, text)
		end,
		Show = function(self)
			self.isShown = true
		end,
	}
	GameTooltip_Hide = function()
		GameTooltip.isShown = false
	end

	SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 1, IG_CHARACTER_INFO_OPEN = 2, IG_CHARACTER_INFO_CLOSE = 3 }
	PlaySound = function(sound)
		assert(sound, "unknown sound")
	end

	-- client.popup is the open question: { which, text, data }.
	StaticPopupDialogs = {}
	StaticPopup_Show = function(which, text, text2, data)
		local dialog = assert(StaticPopupDialogs[which], "unknown question")
		client.popup = { which = which, text = dialog.text:format(text, text2), data = data }
	end

	Settings = {
		RegisterCanvasLayoutCategory = function(frame, name)
			return { frame = frame, name = name }
		end,
		RegisterAddOnCategory = function(category)
			client.optionsPage = category
		end,
	}

	-- As in the game, setting up the color picker reports the new color with the opacity of the one before.
	client.colorPicker = { alpha = 1 }
	ColorPickerFrame = {
		SetupColorPickerAndShow = function(_, info)
			local picker = client.colorPicker
			picker.info, picker.r, picker.g, picker.b = info, info.r, info.g, info.b
			info.swatchFunc()
			picker.alpha = info.opacity
		end,
		GetColorRGB = function()
			return client.colorPicker.r, client.colorPicker.g, client.colorPicker.b
		end,
		GetColorAlpha = function()
			return client.colorPicker.alpha
		end,
	}
end

--- Blizzard's raid frames, as far as the addon is concerned.
local function AddUnitFrames(client)
	CompactPartyFrame = Widgets.Create("Frame", nil, UIParent)
	CompactRaidFrameContainer = Widgets.Create("Frame", nil, UIParent)

	-- Blizzard's own shield starts after health and heals, ends at the edge of the frame, and is hidden without space.
	-- The glow is shown if there isn't enough space.
	CompactUnitFrame_UpdateHealPrediction = function(frame)
		local unit = client.units[frame.displayedUnit]
		frame.healthBar:SetMinMaxValues(0, client.Amount(unit.max))
		frame.healthBar:SetValue(client.Amount(unit.health))
		local width = frame.healthBar:GetWidth()
		local start = math.min(unit.health + (unit.heals or 0), unit.max) / unit.max
		local missing = 1 - start
		local part = client.showsIncomingHeals and math.min(unit.absorb / unit.max, missing) or 0
		if part > 0 then -- otherwise it is hidden where it was
			frame.totalAbsorb:ClearAllPoints()
			frame.totalAbsorb:SetPoint("TOPLEFT", frame.healthBar, "TOPLEFT", start * width, 0)
			frame.totalAbsorb:SetPoint("BOTTOMLEFT", frame.healthBar, "BOTTOMLEFT", start * width, 0)
			frame.totalAbsorb:SetWidth(part * width)
		end
		frame.totalAbsorb:SetShown(part > 0)
		frame.totalAbsorbOverlay:SetShown(part > 0)
		frame.TotalAbsorbLeftShadow:SetShown(part > 0)
		frame.overAbsorbGlow:SetShown(client.showsIncomingHeals and unit.absorb / unit.max > missing)
	end

	UnitGetTotalAbsorbs = function(unit)
		return client.Amount(client.units[unit].absorb)
	end
end

--- Adds a unit frame of 102 x 40, so that its health bar is 100 wide.
local function AddUnitFrame(client, parent, unit)
	local frame = Widgets.Create("Button", nil, parent)
	frame.unit, frame.displayedUnit = unit, unit
	frame:SetSize(102, 40)
	frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 200, -200)
	frame.healthBar = Widgets.Create("StatusBar", nil, frame)
	frame.healthBar:SetPoint("TOPLEFT", 1, -1)
	frame.healthBar:SetPoint("BOTTOMRIGHT", -1, 1)
	for _, key in ipairs({ "totalAbsorb", "totalAbsorbOverlay", "overAbsorbGlow", "TotalAbsorbLeftShadow" }) do
		frame[key] = frame:CreateTexture()
		frame[key]:Hide()
	end
	client.units[unit] = client.units[unit] or { health = 100, max = 100, absorb = 0 }
	return frame
end

function M.New()
	local client = {
		frames = {},
		chat = {},
		timers = {},
		units = {}, -- [unit] = { health, max, absorb, heals }
		inCombat = false, -- if true, amounts are secret
		showsIncomingHeals = true,
		missingAtlases = {},
		oldAddOns = {}, -- [folder] = { loadOnDemand, disabled, broken = "REASON", load = function }
		character = "Thrainn",
	}
	function client.Amount(number)
		return client.inCombat and Widgets.Secret(number) or number
	end
	function client.AddUnitFrame(parent, unit)
		return AddUnitFrame(client, parent, unit)
	end

	for name in pairs(_G) do -- from the test before
		if name:find("^SLASH_") or name:find("^" .. ADDON_NAME .. "Window") then
			_G[name] = nil
		end
	end
	AddTables()
	AddUserInterface(client)
	AddUnitFrames(client)
	SlashCmdList = {}
	LibStub = nil

	hooksecurefunc = function(name, hook)
		local original = assert(_G[name], "there is no function " .. name)
		_G[name] = function(...)
			original(...)
			hook(...)
		end
	end
	C_Timer = {
		After = function(_, callback)
			table.insert(client.timers, callback)
		end,
	}
	C_Texture = {
		GetAtlasInfo = function(atlas)
			return not client.missingAtlases[atlas] and { width = 16, height = 16 } or nil
		end,
	}
	C_CVar = {
		GetCVarBool = function(name)
			assert(name == "raidFramesDisplayIncomingHeals", "unknown setting of the game")
			return client.showsIncomingHeals
		end,
	}
	UnitName = function()
		return client.character
	end
	GetRealmName = function()
		return "Proudmoore"
	end
	-- With a secret number, the text is secret as well.
	BreakUpLargeNumbers = function(number)
		local text = tostring(math.floor(Widgets.Reveal(number)))
		text = text:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
		return Widgets.IsSecret(number) and Widgets.Secret(text) or text
	end
	AbbreviateNumbers = function(number)
		local text = math.floor(Widgets.Reveal(number) / 1000) .. "K"
		return Widgets.IsSecret(number) and Widgets.Secret(text) or text
	end
	AbbreviateLargeNumbers = function(number)
		return Widgets.Reveal(number) < 100000 and BreakUpLargeNumbers(number) or AbbreviateNumbers(number)
	end

	C_AddOns = {
		DoesAddOnExist = function(name)
			return client.oldAddOns[name] ~= nil
		end,
		IsAddOnLoadOnDemand = function(name)
			return client.oldAddOns[name].loadOnDemand == true
		end,
		EnableAddOn = function(name)
			client.oldAddOns[name].disabled = false
		end,
		-- A disabled addon can't be loaded. Otherwise it runs before LoadAddOn returns.
		LoadAddOn = function(name)
			local addon = client.oldAddOns[name]
			local reason = addon.disabled and "DISABLED" or addon.broken
			if reason then
				return false, reason
			end
			addon.load()
			return true
		end,
	}
	ADDON_LOAD_FAILED = "Couldn't load %s: %s"
	ADDON_INTERFACE_VERSION = "Out of date"

	--- Loads the addon's files in the order of the TOC, and returns its namespace.
	function client.LoadFiles()
		client.ns = {}
		for _, path in ipairs(M.TocFiles(TOC)) do
			assert(loadfile(path))(ADDON_NAME, client.ns)
		end
		return client.ns
	end

	function client.Fire(event, ...)
		for _, frame in ipairs(client.frames) do
			if frame.events[event] then
				Widgets.Fire(frame, "OnEvent", event, ...)
			end
		end
	end

	--- Loads the addon and logs in. The saved settings have to be set before this.
	function client.LogIn()
		client.LoadFiles()
		client.Fire("ADDON_LOADED", ADDON_NAME)
		client.Fire("PLAYER_LOGIN")
		return client.ns
	end

	function client.RunTimers()
		local timers = client.timers
		client.timers = {}
		for _, callback in ipairs(timers) do
			callback()
		end
	end

	--- Accepts the open question. `name` is what the player types into it.
	function client.Accept(name)
		local popup = client.popup
		client.popup = nil
		local editBox = {
			GetText = function()
				return name
			end,
		}
		local staysOpen = StaticPopupDialogs[popup.which].OnAccept({
			GetEditBox = function()
				return editBox
			end,
		}, popup.data)
		if staysOpen then
			client.popup = popup
		end
	end

	return client
end

return M
