--- Tests for carrying settings over from the old folder name.
--
-- They play through whole sessions: the game reads the settings files, the addon starts, and the
-- files are written again at logout. `self.files` stands for the files on disk, by folder name.

local lu = require("luaunit")
local load_addon = require("load_addon")

local FILES = { "Constants.lua", "Addon.lua", "SettingsImport.lua", "Core.lua", "ChatCommands.lua" }

local NEW, OLD = "OvershieldsReforged", "Overshields_Reforged"
local VARIABLES = { "OvershieldsReforgedDB", "OvershieldsReforgedBench" }

local function Copy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in pairs(value) do
		copy[key] = Copy(child)
	end
	return copy
end

TestSettingsImport = {}

function TestSettingsImport:setUp()
	self.files = {}
	self.oldAddOn = {
		loadOnDemand = true,
		load = function()
			self:Read(OLD)
		end,
	}
	self.oldAddOnInstalled = true
end

function TestSettingsImport:tearDown()
	for _, name in ipairs(VARIABLES) do
		_G[name] = nil
	end
end

--- The game runs the settings file of an addon when it loads that addon.
function TestSettingsImport:Read(folder)
	self.loaded[folder] = true
	for _, name in ipairs(self.files[folder] and VARIABLES or {}) do
		_G[name] = Copy(self.files[folder][name])
	end
end

function TestSettingsImport:LogIn()
	self:tearDown()
	self.loaded = {}

	local _, wow_stub = load_addon.NewNamespace(FILES)
	wow_stub.oldAddOns[OLD] = self.oldAddOnInstalled and self.oldAddOn or nil

	-- As AceDB does: use the saved table, or start a new one.
	function OvershieldsReforged:InitializeDatabase()
		OvershieldsReforgedDB = OvershieldsReforgedDB or {}
	end
	function OvershieldsReforged:SetupOptions() end

	self:Read(NEW)
	for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN" }) do
		for _, frame in ipairs(wow_stub.createdFrames) do
			if frame.events and frame.events[event] then
				frame:FireEvent(event, NEW)
			end
		end
	end
	self.messages = wow_stub.chatMessages
end

function TestSettingsImport:LogOut()
	for folder in pairs(self.loaded) do
		self.files[folder] = {}
		for _, name in ipairs(VARIABLES) do
			self.files[folder][name] = Copy(_G[name])
		end
	end
end

function TestSettingsImport:testTheFirstLoginAfterTheRenameKeepsTheSettings()
	self.files[OLD] = { OvershieldsReforgedDB = { color = "blue" }, OvershieldsReforgedBench = { 1, 2 } }

	self:LogIn()

	lu.assertEquals(OvershieldsReforgedDB, { color = "blue" })
	lu.assertEquals(OvershieldsReforgedBench, { 1, 2 })
	lu.assertEquals(self.messages, {
		"|cff33ff99Overshields Reforged|r: Your settings were carried over. "
			.. "You can delete the Overshields_Reforged folder.",
	})
end

function TestSettingsImport:testLaterLoginsUseTheNewSettingsAndSayNothing()
	self.files[OLD] = { OvershieldsReforgedDB = { color = "blue" } }
	self:LogIn()
	self:LogOut()

	self:LogIn()
	OvershieldsReforgedDB.color = "red"
	self:LogOut()
	self:LogIn()

	lu.assertEquals(OvershieldsReforgedDB, { color = "red" })
	lu.assertNil(self.loaded[OLD], "the old folder has to be loaded only once")
	lu.assertEquals(self.messages, {})
end

function TestSettingsImport:testTheOldFolderCanBeDeletedAfterward()
	self.files[OLD] = { OvershieldsReforgedDB = { color = "blue" } }
	self:LogIn()
	self:LogOut()

	self.oldAddOnInstalled = false
	self:LogIn()

	lu.assertEquals(OvershieldsReforgedDB, { color = "blue" })
end

function TestSettingsImport:testResettingDoesNotBringTheOldSettingsBack()
	self.files[OLD] = { OvershieldsReforgedDB = { color = "blue" } }
	self:LogIn()
	self:LogOut()
	self:LogIn()

	_G.ReloadUI = function()
		self:LogOut()
		self:LogIn()
	end
	StaticPopupDialogs.OVERSHIELDSREFORGED_RESET.OnAccept()
	_G.ReloadUI = nil

	lu.assertEquals(OvershieldsReforgedDB, {})
	lu.assertEquals(self.messages, {})
end

function TestSettingsImport:testANewPlayerSeesNothing()
	self:LogIn()

	lu.assertEquals(OvershieldsReforgedDB, {})
	lu.assertEquals(self.messages, {})
end

function TestSettingsImport:testStartsWithoutTheOldFolder()
	self.oldAddOnInstalled = false

	self:LogIn()

	lu.assertEquals(OvershieldsReforgedDB, {})
	lu.assertEquals(self.messages, {})
end

function TestSettingsImport:testWorksIfTheOldVersionWasDisabled()
	self.files[OLD] = { OvershieldsReforgedDB = { color = "blue" } }
	self.oldAddOn.disabled = true

	self:LogIn()

	lu.assertEquals(OvershieldsReforgedDB, { color = "blue" })
end

function TestSettingsImport:testNeverLoadsARealOldVersion()
	self.files[OLD] = { OvershieldsReforgedDB = { color = "blue" } }
	self.oldAddOn.loadOnDemand = false

	self:LogIn()

	lu.assertNil(self.loaded[OLD])
end

function TestSettingsImport:testSaysWhyTheOldSettingsCouldNotBeLoaded()
	self.files[OLD] = { OvershieldsReforgedDB = { color = "blue" } }
	self.oldAddOn.broken = "INTERFACE_VERSION"

	self:LogIn()

	lu.assertEquals(self.messages, {
		"|cff33ff99Overshields Reforged|r: Couldn't load Overshields_Reforged: Out of date",
	})
end
