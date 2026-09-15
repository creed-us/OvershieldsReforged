--- Tests for the settings seam.
--
-- Everything else in the addon now reads its configuration through this file, so the
-- interesting cases are the ones where it has to be more than a table lookup: a value the
-- current build no longer accepts, a store that hasn't been bound yet, and the difference
-- between the two kinds of listener. That last distinction is the one most likely to be
-- "simplified" away later by someone who sees two lists doing the same thing.

local lu = require("luaunit")
local load_addon = require("load_addon")

local FILES = {
	"Constants.lua",
	"Settings.lua",
	"ProfileDefaults.lua",
	"ProfileMigration.lua",
}

local function NewSettings(profile)
	local ns, stub = load_addon.NewNamespace(FILES)
	if profile ~= nil then
		ns.Settings.Bind(profile)
	end
	return ns, stub
end

-------------------------------------------------------------------------------

TestBinding = {}

function TestBinding:testHandsBackTheBoundProfile()
	local profile = { absorbTexture = "custom" }
	local ns = NewSettings(profile)

	lu.assertIs(ns.Settings.Profile(), profile,
		"the pipeline fetches this once per cycle and passes it down; it must be the real table")
end

function TestBinding:testReportsNoProfileBeforeTheDatabaseIsReady()
	local ns = NewSettings()

	lu.assertNil(ns.Settings.Profile(),
		"every pipeline entry point checks this to avoid running before initialisation")
end

function TestBinding:testRebindingReplacesTheProfile()
	local first, second = { absorbTexture = "a" }, { absorbTexture = "b" }
	local ns = NewSettings(first)

	ns.Settings.Bind(second)

	lu.assertIs(ns.Settings.Profile(), second, "a profile switch replaces the whole table")
end

-------------------------------------------------------------------------------

TestGet = {}

function TestGet:testReturnsTheStoredValue()
	local ns = NewSettings({ absorbBlendMode = "MOD" })

	lu.assertEquals(ns.Settings.Get("absorbBlendMode"), "MOD")
end

function TestGet:testReturnsFalseRatherThanTheDefault()
	-- The scope toggles are booleans and default to true. Reading a stored `false` as
	-- "missing" would make disabling party frames impossible.
	local ns = NewSettings({ enableParty = false })

	lu.assertFalse(ns.Settings.Get("enableParty"))
end

function TestGet:testFallsBackToTheDefaultWhenMissing()
	local ns = NewSettings({})

	lu.assertEquals(ns.Settings.Get("absorbBlendMode"),
		ns.ProfileDefaults.profile.absorbBlendMode)
end

function TestGet:testFallsBackToTheDefaultWhenNothingIsBound()
	local ns = NewSettings()

	lu.assertEquals(ns.Settings.Get("absorbBlendMode"),
		ns.ProfileDefaults.profile.absorbBlendMode)
end

function TestGet:testRejectsAnAnchorModeThisBuildNoLongerHas()
	-- A profile written by an older build can name a mode with no handler. The silent
	-- failure is a bar that quietly falls back to default positioning, so the seam
	-- substitutes the default on read instead.
	local ns = NewSettings({ anchorModeShielded = "retired_mode" })

	lu.assertEquals(ns.Settings.Get("anchorModeShielded"),
		ns.ProfileDefaults.profile.anchorModeShielded)
end

function TestGet:testKeepsAnAnchorModeThisBuildStillHas()
	local ns = NewSettings({ anchorModeShielded = "frame_left" })

	lu.assertEquals(ns.Settings.Get("anchorModeShielded"), "frame_left")
end

function TestGet:testValidatesBothAnchorSettings()
	local ns = NewSettings({ anchorModeOvershielded = "nonsense" })

	lu.assertEquals(ns.Settings.Get("anchorModeOvershielded"),
		ns.ProfileDefaults.profile.anchorModeOvershielded)
end

function TestGet:testLeavesUnvalidatedKeysAlone()
	-- Only the keys in VALIDATORS are checked; an arbitrary texture path is the user's
	-- business and must survive a read untouched.
	local ns = NewSettings({ absorbTexture = "Interface\\Anything\\AtAll" })

	lu.assertEquals(ns.Settings.Get("absorbTexture"), "Interface\\Anything\\AtAll")
end

-------------------------------------------------------------------------------

TestSet = {}

function TestSet:testWritesThroughToTheProfile()
	local profile = {}
	local ns = NewSettings(profile)

	ns.Settings.Set("absorbBlendMode", "ALPHAKEY")

	lu.assertEquals(profile.absorbBlendMode, "ALPHAKEY",
		"the stored table is what gets saved; the seam must not keep a private copy")
end

function TestSet:testIsHarmlessBeforeAnythingIsBound()
	local ns = NewSettings()

	ns.Settings.Set("absorbBlendMode", "ALPHAKEY")
end

function TestSet:testAnnouncesTheChange()
	local ns, stub = NewSettings({})
	local calls = 0
	ns.Settings.OnChanged(function() calls = calls + 1 end)

	ns.Settings.Set("absorbBlendMode", "ALPHAKEY")
	stub.FlushTimers()

	lu.assertEquals(calls, 1)
end

function TestSet:testAnnouncesEvenWhenTheValueIsUnchanged()
	-- The per-group Reset buttons rewrite every key in the group. Making them work out
	-- which ones actually moved would be the caller's problem for no gain.
	local ns, stub = NewSettings({ absorbBlendMode = "ADD" })
	local calls = 0
	ns.Settings.OnChanged(function() calls = calls + 1 end)

	ns.Settings.Set("absorbBlendMode", "ADD")
	stub.FlushTimers()

	lu.assertEquals(calls, 1)
end

-------------------------------------------------------------------------------

TestChangeNotification = {}

function TestChangeNotification:setUp()
	self.ns, self.stub = NewSettings({})
	self.order = {}
end

function TestChangeNotification:testDeferredListenersDoNotRunSynchronously()
	local order = self.order
	self.ns.Settings.OnChanged(function() order[#order + 1] = "deferred" end)

	self.ns.Settings.Set("absorbBlendMode", "MOD")

	lu.assertEquals(order, {}, "the expensive reaction waits for the coalescing window")
end

function TestChangeNotification:testImmediateListenersRunSynchronously()
	local order = self.order
	self.ns.Settings.OnChangedNow(function() order[#order + 1] = "immediate" end)

	self.ns.Settings.Set("absorbBlendMode", "MOD")

	lu.assertEquals(order, { "immediate" })
end

function TestChangeNotification:testImmediateListenersRunBeforeDeferredOnes()
	-- Hibernation is immediate and the appearance refresh is deferred, and the refresh
	-- checks ns.hibernating. Reversing them would refresh against the old answer.
	local order = self.order
	self.ns.Settings.OnChangedNow(function() order[#order + 1] = "immediate" end)
	self.ns.Settings.OnChanged(function() order[#order + 1] = "deferred" end)

	self.ns.Settings.Set("absorbBlendMode", "MOD")
	self.stub.FlushTimers()

	lu.assertEquals(order, { "immediate", "deferred" })
end

function TestChangeNotification:testABurstOfChangesRefreshesOnce()
	-- Dragging a colour picker writes on every mouse movement.
	local calls = 0
	self.ns.Settings.OnChanged(function() calls = calls + 1 end)

	self.ns.Settings.Set("absorbBlendMode", "MOD")
	self.ns.Settings.Set("absorbBlendMode", "ADD")
	self.ns.Settings.Set("absorbBlendMode", "BLEND")
	self.stub.FlushTimers()

	lu.assertEquals(calls, 1, "only the last change in a burst may run the deferred pass")
end

function TestChangeNotification:testImmediateListenersAreNotCoalesced()
	local calls = 0
	self.ns.Settings.OnChangedNow(function() calls = calls + 1 end)

	self.ns.Settings.Set("absorbBlendMode", "MOD")
	self.ns.Settings.Set("absorbBlendMode", "ADD")

	lu.assertEquals(calls, 2, "hibernation must see every change, not the last of a burst")
end

function TestChangeNotification:testEveryRegisteredListenerRuns()
	local calls = {}
	self.ns.Settings.OnChanged(function() calls[#calls + 1] = "a" end)
	self.ns.Settings.OnChanged(function() calls[#calls + 1] = "b" end)

	self.ns.Settings.Set("absorbBlendMode", "MOD")
	self.stub.FlushTimers()

	lu.assertEquals(calls, { "a", "b" })
end

function TestChangeNotification:testCanBeAnnouncedWithoutASet()
	-- A profile switch replaces the whole table; announcing key by key would be wrong.
	local calls = 0
	self.ns.Settings.OnChanged(function() calls = calls + 1 end)

	self.ns.Settings.NotifyChanged()
	self.stub.FlushTimers()

	lu.assertEquals(calls, 1)
end

function TestChangeNotification:testALaterBurstStillRuns()
	-- The coalescing token must not latch: a second burst after the first has drained
	-- needs its own refresh.
	local calls = 0
	self.ns.Settings.OnChanged(function() calls = calls + 1 end)

	self.ns.Settings.Set("absorbBlendMode", "MOD")
	self.stub.FlushTimers()
	self.ns.Settings.Set("absorbBlendMode", "ADD")
	self.stub.FlushTimers()

	lu.assertEquals(calls, 2)
end
