--- Tests for the saved settings and profiles.

local lu = require("luaunit")
local client = require("client")

local ME = "Thrainn - Proudmoore"

TestSettings = {}

function TestSettings:setUp()
	OvershieldsReforgedDB = nil
	self.client = client.New()
end

function TestSettings:tearDown()
	OvershieldsReforgedDB = nil
end

function TestSettings:Load(saved)
	OvershieldsReforgedDB = saved
	self.ns = self.client.LogIn()
	self.settings = self.ns.Settings
end

function TestSettings:testANewPlayerGetsTheDefaults()
	self:Load(nil)

	lu.assertEquals(self.settings.profile, self.ns.Defaults)
	lu.assertEquals(self.settings.ProfileName(), "Default")
end

function TestSettings:testChangesDoNotAffectTheDefaults()
	self:Load(nil)
	self.settings.profile.absorbColor.r = 0

	lu.assertEquals(self.ns.Defaults.absorbColor.r, 1)
end

function TestSettings:testKeepsSettingsFromOlderVersions()
	-- They left out everything that was the same as the default, even inside a color.
	self:Load({
		profileKeys = { [ME] = "Healer", ["Other - Proudmoore"] = "Default" },
		profiles = { Healer = { absorbColor = { g = 0.5 }, enablePets = true, profileVersion = 1 }, Default = {} },
	})

	lu.assertEquals(self.settings.ProfileName(), "Healer")
	lu.assertEquals(self.settings.profile.absorbColor, { r = 1, g = 0.5, b = 1, a = 0.75 })
	lu.assertTrue(self.settings.profile.enablePets)
	lu.assertEquals(self.settings.profile.anchorModeOvershielded, "frame_right")
	lu.assertEquals(self.settings.ProfileNames(), { "Default", "Healer" })
end

function TestSettings:testReplacesValuesThatDoNotWork()
	self.client.missingAtlases["old-spark"] = true
	self:Load({
		profiles = {
			Default = {
				anchorModeShielded = "gone",
				absorbBlendMode = "GONE",
				amountFormat = "gone",
				amountPosition = "GONE",
				overAbsorbGlowTexture = "old-spark",
				absorbColor = "red",
				enableRaid = "yes",
				overlayColor = { a = "x" },
			},
		},
	})

	lu.assertEquals(self.settings.profile, self.ns.Defaults)
end

function TestSettings:testKeepsTexturesThatAreNumbers()
	self:Load({ profiles = { Default = { absorbTexture = 12345 } } })

	lu.assertEquals(self.settings.profile.absorbTexture, 12345)
end

function TestSettings:testNewProfilesStartWithTheCurrentSettings()
	self:Load(nil)
	self.settings.Set("absorbColor", { r = 0, g = 0, b = 1, a = 1 })

	lu.assertTrue(self.settings.CreateProfile("  Raid Night "))
	self.settings.profile.absorbColor.r = 0.5

	lu.assertEquals(self.settings.ProfileName(), "Raid Night")
	lu.assertEquals(self.settings.profile.absorbColor.b, 1)
	lu.assertEquals(OvershieldsReforgedDB.profiles.Default.absorbColor.r, 0)
end

function TestSettings:testProfilesNeedANewName()
	self:Load(nil)

	lu.assertFalse(self.settings.CreateProfile("   "))
	lu.assertFalse(self.settings.CreateProfile("Default"))
	lu.assertEquals(self.settings.ProfileNames(), { "Default" })
end

function TestSettings:testCopiesAProfile()
	self:Load({ profiles = { Default = {}, Healer = { enablePets = true } } })

	self.settings.CopyProfile("Healer")
	self.settings.Set("enableRaid", false)

	lu.assertEquals(self.settings.ProfileName(), "Default")
	lu.assertTrue(self.settings.profile.enablePets)
	lu.assertNil(OvershieldsReforgedDB.profiles.Healer.enableRaid)
end

function TestSettings:testDeletingAProfileMovesItsCharactersToTheDefault()
	self:Load({
		profileKeys = { ["Other - Proudmoore"] = "Healer" },
		profiles = { Default = {}, Healer = {} },
	})

	self.settings.DeleteProfile("Healer")
	self.settings.DeleteProfile("Default") -- it is in use

	lu.assertEquals(self.settings.ProfileNames(), { "Default" })
	lu.assertEquals(OvershieldsReforgedDB.profileKeys, { [ME] = "Default" })
end

function TestSettings:testResettingTheLookKeepsTheFramesItIsShownOn()
	self:Load({ profiles = { Default = { enablePets = true, enableRaid = false, showAmount = true } } })

	self.settings.ResetLook()

	lu.assertFalse(self.settings.profile.showAmount)
	lu.assertTrue(self.settings.profile.enablePets)
	lu.assertFalse(self.settings.profile.enableRaid)
end

function TestSettings:testListenersLearnWhatChanged()
	self:Load(nil)
	local changes = {}
	self.settings.OnChange(function(key)
		table.insert(changes, key or "several")
	end)

	self.settings.Set("showAmount", true)
	self.settings.UseProfile("Default")

	lu.assertEquals(changes, { "showAmount", "several" })
end
