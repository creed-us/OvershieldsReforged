--- Tests for the lists of textures.

local lu = require("luaunit")
local client = require("client")

TestTextures = {}

function TestTextures:setUp()
	OvershieldsReforgedDB = nil
	self.client = client.New()
	self.textures = self.client.LogIn().Textures
end

function TestTextures:tearDown()
	OvershieldsReforgedDB, LibStub = nil, nil
end

local function Names(choices)
	local names = {}
	for index, choice in ipairs(choices) do
		names[index] = choice[2]
	end
	return names
end

function TestTextures:testNothingIsListedTwice()
	for _, list in ipairs({ "Bars", "Patterns", "Glows" }) do
		local seen = {}
		for _, choice in ipairs(self.textures[list]()) do
			for _, value in ipairs({ choice[1], choice[2] }) do
				lu.assertNil(seen[value], value)
				seen[value] = true
			end
		end
	end
end

function TestTextures:testLeavesOutGlowsThatTheGameNoLongerHas()
	self.client.missingAtlases["Insanity-Spark"] = true

	lu.assertNotTableContains(Names(self.textures.Glows()), "Insanity")
end

function TestTextures:testOffersTexturesOfOtherAddons()
	local media = {
		statusbar = {
			["Fancy Bar"] = "a\\fancy",
			["Big Spark"] = "a\\spark",
			Same = "Interface\\RaidFrame\\Shield-Fill",
		},
	}
	local library = {
		List = function(_, kind)
			local names = {}
			for name in pairs(media[kind] or {}) do
				names[#names + 1] = name
			end
			table.sort(names)
			return names
		end,
		Fetch = function(_, kind, name)
			return media[kind][name]
		end,
	}
	LibStub = function(name, isSilent)
		lu.assertEquals(name, "LibSharedMedia-3.0")
		lu.assertTrue(isSilent, "otherwise it raises an error without the library")
		return library
	end

	lu.assertEquals(Names(self.textures.Bars()), { "Default", "Smooth", "Flat", "Big Spark", "Fancy Bar" })
	lu.assertTableContains(Names(self.textures.Glows()), "Big Spark")
	lu.assertNotTableContains(Names(self.textures.Glows()), "Fancy Bar")
end

function TestTextures:testWorksIfTheLibraryIsMissing()
	LibStub = function() end

	lu.assertEquals(Names(self.textures.Bars()), { "Default", "Smooth", "Flat" })
end
