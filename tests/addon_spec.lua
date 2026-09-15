--- Tests for the addon object that replaced AceAddon-3.0, AceConsole-3.0 and AceEvent-3.0.
--
-- The value of this file is entirely in the edges, because the happy path is three lines
-- long and obviously correct. What isn't obvious: that OnEnable can never run before
-- OnInitialize, that a second ADDON_LOADED for some other addon doesn't re-initialise us,
-- and that Print produces the same string AceConsole did — that last one is the difference
-- between "no behaviour change" being true and being assumed.

local lu = require("luaunit")
local load_addon = require("load_addon")

local FILES = { "Constants.lua", "Addon.lua" }

local ADDON_NAME = "Overshields_Reforged"

--- The frame Addon.lua registers its lifecycle events on.
local function LifecycleFrame(wow_stub)
	for _, frame in ipairs(wow_stub.createdFrames) do
		if frame.events and (frame.events.ADDON_LOADED or frame.events.PLAYER_LOGIN) then
			return frame
		end
	end
	return nil
end

local function Load()
	local ns, wow_stub = load_addon.NewNamespace(FILES)
	return ns, wow_stub, LifecycleFrame(wow_stub)
end

-------------------------------------------------------------------------------

TestAddonObject = {}

function TestAddonObject:testPublishesTheGlobalWithItsName()
	Load()

	lu.assertNotNil(OvershieldsReforged, "other files index this global at load time")
	lu.assertEquals(OvershieldsReforged.name, ADDON_NAME)
end

-------------------------------------------------------------------------------

TestPrint = {}

function TestPrint:setUp()
	self.ns, self.wow_stub = Load()
end

function TestPrint:testMatchesTheFormatAceConsoleProduced()
	OvershieldsReforged:Print("Version: 1.2.3")

	lu.assertEquals(self.wow_stub.chatMessages[1],
		"|cff33ff99" .. ADDON_NAME .. "|r: Version: 1.2.3")
end

function TestPrint:testJoinsMultipleArgumentsWithSpaces()
	OvershieldsReforged:Print("Party:", "On")

	lu.assertEquals(self.wow_stub.chatMessages[1],
		"|cff33ff99" .. ADDON_NAME .. "|r: Party: On")
end

function TestPrint:testStringifiesNonStrings()
	OvershieldsReforged:Print(7, true)

	lu.assertEquals(self.wow_stub.chatMessages[1],
		"|cff33ff99" .. ADDON_NAME .. "|r: 7 true")
end

function TestPrint:testDoesNotLeakArgumentsFromALongerPreviousCall()
	-- The buffer is reused; a bounded concat is what stops call two from printing call
	-- one's trailing arguments.
	OvershieldsReforged:Print("a", "b", "c")
	OvershieldsReforged:Print("d")

	lu.assertEquals(self.wow_stub.chatMessages[2], "|cff33ff99" .. ADDON_NAME .. "|r: d")
end

-------------------------------------------------------------------------------

TestRegisterChatCommand = {}

function TestRegisterChatCommand:setUp()
	self.ns, self.wow_stub = Load()
end

function TestRegisterChatCommand:testWiresTheSlashTokenAndHandler()
	OvershieldsReforged:RegisterChatCommand("osr", function() end)

	lu.assertEquals(_G.SLASH_OVERSHIELDS_REFORGED_OSR1, "/osr")
	lu.assertIsFunction(SlashCmdList.OVERSHIELDS_REFORGED_OSR)
end

function TestRegisterChatCommand:testCallsAFunctionHandlerWithTheAddonAsSelf()
	local seen = {}
	OvershieldsReforged:RegisterChatCommand("osr", function(self, input)
		seen.self, seen.input = self, input
	end)

	SlashCmdList.OVERSHIELDS_REFORGED_OSR("status")

	lu.assertIs(seen.self, OvershieldsReforged)
	lu.assertEquals(seen.input, "status")
end

function TestRegisterChatCommand:testResolvesAMethodNameAtCallTimeNotRegistrationTime()
	-- Core.lua registers "HandleSlashCommand" before ChatCommands.lua defines it. Resolving
	-- the name eagerly would capture nil and break every slash command in the addon.
	OvershieldsReforged:RegisterChatCommand("osr", "HandleSlashCommand")

	local seen = nil
	function OvershieldsReforged:HandleSlashCommand(input)
		seen = input
	end

	SlashCmdList.OVERSHIELDS_REFORGED_OSR("version")

	lu.assertEquals(seen, "version")
end

function TestRegisterChatCommand:testLowercasesTheSlashToken()
	OvershieldsReforged:RegisterChatCommand("OSR", function() end)

	lu.assertEquals(_G.SLASH_OVERSHIELDS_REFORGED_OSR1, "/osr")
end

-------------------------------------------------------------------------------

TestLifecycle = {}

function TestLifecycle:setUp()
	self.ns, self.wow_stub, self.frame = Load()
	self.order = {}

	-- Recorded on an upvalue rather than on the addon object, so the assertions can't be
	-- satisfied by the lifecycle accidentally writing to a field of the same name.
	local order = self.order
	function OvershieldsReforged:OnInitialize() order[#order + 1] = "init" end
	function OvershieldsReforged:OnEnable() order[#order + 1] = "enable" end
end

function TestLifecycle:testRegistersForBothLifecycleEvents()
	lu.assertNotNil(self.frame, "the lifecycle frame must exist")
	lu.assertTrue(self.frame.events.ADDON_LOADED)
	lu.assertTrue(self.frame.events.PLAYER_LOGIN)
end

function TestLifecycle:testInitializesOnOurOwnAddonLoaded()
	self.frame:FireEvent("ADDON_LOADED", ADDON_NAME)

	lu.assertEquals(self.order, { "init" })
end

function TestLifecycle:testIgnoresAddonLoadedForOtherAddons()
	self.frame:FireEvent("ADDON_LOADED", "SomeOtherAddon")

	lu.assertEquals(self.order, {}, "another addon loading must not initialise us")
	lu.assertTrue(self.frame.events.ADDON_LOADED,
		"and must not consume the registration we still need")
end

function TestLifecycle:testStopsListeningOnceInitialized()
	self.frame:FireEvent("ADDON_LOADED", ADDON_NAME)
	local delivered = self.frame:FireEvent("ADDON_LOADED", ADDON_NAME)

	lu.assertFalse(delivered, "the registration must be dropped after the first match")
	lu.assertEquals(self.order, { "init" })
end

function TestLifecycle:testEnablesAtLoginAfterInitializing()
	self.frame:FireEvent("ADDON_LOADED", ADDON_NAME)
	self.frame:FireEvent("PLAYER_LOGIN")

	lu.assertEquals(self.order, { "init", "enable" })
end

function TestLifecycle:testInitializesBeforeEnablingEvenIfAddonLoadedNeverArrived()
	-- OnEnable reads self.db, which OnInitialize creates. If the ordering were ever
	-- violated the failure would surface as a nil index inside the Blizzard hook.
	self.frame:FireEvent("PLAYER_LOGIN")

	lu.assertEquals(self.order, { "init", "enable" })
end

function TestLifecycle:testInitializesOnlyOnce()
	self.frame:FireEvent("ADDON_LOADED", ADDON_NAME)
	self.frame:FireEvent("PLAYER_LOGIN")

	local initCount = 0
	for _, step in ipairs(self.order) do
		if step == "init" then initCount = initCount + 1 end
	end

	lu.assertEquals(initCount, 1)
end

function TestLifecycle:testEnablesOnlyOnce()
	self.frame:FireEvent("PLAYER_LOGIN")
	local delivered = self.frame:FireEvent("PLAYER_LOGIN")

	lu.assertFalse(delivered)
	lu.assertEquals(self.order, { "init", "enable" })
end

-------------------------------------------------------------------------------

TestLifecycleWithoutHooks = {}

function TestLifecycleWithoutHooks:testToleratesMissingLifecycleMethods()
	-- Nothing in the addon guarantees Core.lua defined them; a nil call here would be a
	-- load-order error reported from the wrong place.
	local _, _, frame = Load()

	frame:FireEvent("ADDON_LOADED", ADDON_NAME)
	frame:FireEvent("PLAYER_LOGIN")
end
