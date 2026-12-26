--- Tests for carrying settings over from the old folder name.
--
-- They play through whole sessions: the game reads the settings files, the addon starts, and the files are written
-- again at logout. `self.files` stands for the files on disk, by folder name.

local lu = require("luaunit")
local client = require("client")

local NEW, OLD = "OvershieldsReforged", "Overshields_Reforged"

local function Saved(texture)
	return { profiles = { Default = { absorbTexture = texture } } }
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
	OvershieldsReforgedDB = nil
end

--- The game runs the settings file of an addon when it loads that addon.
function TestSettingsImport:Read(folder)
	self.loaded[folder] = true
	if self.files[folder] then
		OvershieldsReforgedDB = CopyTable(self.files[folder])
	end
end

function TestSettingsImport:LogIn()
	OvershieldsReforgedDB = nil
	self.loaded = {}
	self.client = client.New()
	self.client.oldAddOns[OLD] = self.oldAddOnInstalled and self.oldAddOn or nil
	self:Read(NEW)
	self.ns = self.client.LogIn()
	self.messages = self.client.chat
end

function TestSettingsImport:LogOut()
	for folder in pairs(self.loaded) do
		self.files[folder] = CopyTable(OvershieldsReforgedDB)
	end
end

function TestSettingsImport:Texture()
	return self.ns.Settings.profile.absorbTexture
end

function TestSettingsImport:testTheFirstLoginAfterTheRenameKeepsTheSettings()
	self.files[OLD] = Saved("a\\blue")

	self:LogIn()

	lu.assertEquals(self:Texture(), "a\\blue")
	lu.assertEquals(self.messages, {
		"|cff33ff99Overshields Reforged|r: Your settings were carried over. "
			.. "You can delete the Overshields_Reforged folder.",
	})
end

function TestSettingsImport:testLaterLoginsUseTheNewSettingsAndSayNothing()
	self.files[OLD] = Saved("a\\blue")
	self:LogIn()
	self:LogOut()

	self:LogIn()
	self.ns.Settings.Set("absorbTexture", "a\\red")
	self:LogOut()
	self:LogIn()

	lu.assertEquals(self:Texture(), "a\\red")
	lu.assertNil(self.loaded[OLD], "the old folder has to be loaded only once")
	lu.assertEquals(self.messages, {})
end

function TestSettingsImport:testTheOldFolderCanBeDeletedAfterward()
	self.files[OLD] = Saved("a\\blue")
	self:LogIn()
	self:LogOut()

	self.oldAddOnInstalled = false
	self:LogIn()

	lu.assertEquals(self:Texture(), "a\\blue")
end

function TestSettingsImport:testResettingDoesNotBringTheOldSettingsBack()
	self.files[OLD] = Saved("a\\blue")
	self:LogIn()

	SlashCmdList.OVERSHIELDSREFORGED("reset")
	self.client.Accept()
	self:LogOut()
	self:LogIn()

	lu.assertEquals(self:Texture(), self.ns.Defaults.absorbTexture)
	lu.assertEquals(self.messages, {})
end

function TestSettingsImport:testANewPlayerSeesNothing()
	self:LogIn()

	lu.assertEquals(self.ns.Settings.profile, self.ns.Defaults)
	lu.assertEquals(self.messages, {})
end

function TestSettingsImport:testStartsWithoutTheOldFolder()
	self.oldAddOnInstalled = false

	self:LogIn()

	lu.assertEquals(self.ns.Settings.profile, self.ns.Defaults)
	lu.assertEquals(self.messages, {})
end

function TestSettingsImport:testWorksIfTheOldVersionWasDisabled()
	self.files[OLD] = Saved("a\\blue")
	self.oldAddOn.disabled = true

	self:LogIn()

	lu.assertEquals(self:Texture(), "a\\blue")
end

function TestSettingsImport:testNeverLoadsARealOldVersion()
	self.files[OLD] = Saved("a\\blue")
	self.oldAddOn.loadOnDemand = false

	self:LogIn()

	lu.assertNil(self.loaded[OLD])
end

function TestSettingsImport:testSaysWhyTheOldSettingsCouldNotBeLoaded()
	self.files[OLD] = Saved("a\\blue")
	self.oldAddOn.broken = "INTERFACE_VERSION"

	self:LogIn()

	lu.assertEquals(self.messages, {
		"|cff33ff99Overshields Reforged|r: Couldn't load Overshields_Reforged: Out of date",
	})
end
