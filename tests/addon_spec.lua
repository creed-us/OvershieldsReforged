--- Tests for starting the addon, its slash commands and its page in the game's options.

local lu = require("luaunit")
local client = require("client")

TestAddon = {}

function TestAddon:setUp()
	OvershieldsReforgedDB = nil
	self.client = client.New()
end

function TestAddon:tearDown()
	OvershieldsReforgedDB = nil
end

function TestAddon:testOnlyCreatesTheGlobalsItNeeds()
	local before = {}
	for name in pairs(_G) do
		before[name] = true
	end

	self.client.LogIn()
	SlashCmdList.OVERSHIELDSREFORGED("")

	local new = {}
	for name in pairs(_G) do
		if not before[name] then
			new[#new + 1] = name
		end
	end
	table.sort(new)
	lu.assertEquals(new, {
		"OvershieldsReforgedDB",
		"OvershieldsReforgedWindow_retail", -- the game closes windows with Escape by their global name
		"SLASH_OVERSHIELDSREFORGED1",
		"SLASH_OVERSHIELDSREFORGED2",
	})
end

function TestAddon:testWaitsForItsOwnSettings()
	local ns = self.client.LoadFiles()

	self.client.Fire("ADDON_LOADED", "AnotherAddon")
	lu.assertNil(ns.Settings.profile)
	self.client.Fire("ADDON_LOADED", "OvershieldsReforged")
	lu.assertNotNil(ns.Settings.profile)
end

function TestAddon:testSaysNothingAtLogin()
	self.client.LogIn()

	lu.assertEquals(self.client.chat, {})
end

function TestAddon:testSlashCommandOpensAndClosesTheWindow()
	self.client.LogIn()

	SlashCmdList.OVERSHIELDSREFORGED("")
	lu.assertTrue(OvershieldsReforgedWindow_retail:IsVisible())
	SlashCmdList.OVERSHIELDSREFORGED(" Options ")
	lu.assertFalse(OvershieldsReforgedWindow_retail:IsVisible())
end

function TestAddon:testResetAsksFirst()
	local ns = self.client.LogIn()
	ns.Settings.Set("showAmount", true)
	ns.Settings.CreateProfile("Healer")

	SlashCmdList.OVERSHIELDSREFORGED("reset")
	lu.assertTrue(ns.Settings.profile.showAmount)
	self.client.Accept()

	lu.assertFalse(ns.Settings.profile.showAmount)
	lu.assertEquals(ns.Settings.ProfileNames(), { "Default" })
end

function TestAddon:testUnknownCommandsShowTheUsage()
	self.client.LogIn()

	SlashCmdList.OVERSHIELDSREFORGED("hibernate")

	lu.assertEquals(#self.client.chat, 1)
	lu.assertStrContains(self.client.chat[1], "/osr opens the options.")
end

function TestAddon:testTheGamesOptionsOpenTheWindow()
	self.client.LogIn()
	local page = self.client.optionsPage
	lu.assertEquals(page.name, "Overshields Reforged")

	page.frame:Show()
	for _, child in ipairs(page.frame.children) do
		if child.kind == "Button" then
			child:PlayerClicks()
		end
	end

	lu.assertTrue(OvershieldsReforgedWindow_retail:IsVisible())
end

function TestAddon:testEveryTextExists()
	-- A missing text returns its own key.
	local L = self.client.LogIn().L
	for _, path in ipairs(client.TocFiles("OvershieldsReforged.toc")) do
		for line in io.lines(path) do
			for key in line:gmatch("%f[%w]L%.([%u_]+)") do
				lu.assertNotEquals(L[key], key, path)
			end
		end
	end
end
