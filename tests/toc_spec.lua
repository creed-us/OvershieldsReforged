--- Tests for the TOC files and the packaging: mistakes in them only show in the game or in a release.

local lu = require("luaunit")
local client = require("client")

local TOC, OLD_TOC = "OvershieldsReforged.toc", "OldSettings/Overshields_Reforged.toc"

local function Read(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end

TestToc = {}

function TestToc:testEveryListedFileExists()
	for _, path in ipairs(client.TocFiles(TOC)) do
		Read(path)
	end
end

function TestToc:testTheFolderNameIsTheSameEverywhere()
	-- The game only finds an addon if its folder and TOC have the same name. The packager takes the folder's name from
	-- .pkgmeta.
	lu.assertEquals(Read(".pkgmeta"):match("package%-as:%s*(%S+)"), "OvershieldsReforged")
	for _, path in ipairs({ TOC, "UI/Looks.lua" }) do
		lu.assertEquals(Read(path):match("Interface\\+AddOns\\+([^\\]+)\\"), "OvershieldsReforged")
	end
end

function TestToc:testPlayersSeeTheNameWithASpace()
	lu.assertEquals(Read(TOC):match("## Title:%s*([^\r\n]+)"), "Overshields Reforged")
end

function TestToc:testTheChangelogExists()
	-- Without it, the packager publishes the commit messages instead.
	Read(assert(Read(".pkgmeta"):match("filename:%s*(%S+)")))
end

function TestToc:testThePicturesExist()
	Read("icon.tga")
	for name in Read("UI/Looks.lua"):gmatch('"(%w+%.tga)"') do
		lu.assertEquals(#Read("Media/" .. name) % 4, 2, name .. " isn't an uncompressed 32-bit TGA")
	end
end

TestOldSettings = {}

function TestOldSettings:testHasTheSameSettingsAndInterfaceAsTheAddon()
	-- An out-of-date addon isn't loaded, and a variable that isn't listed is lost.
	local new, old = Read(TOC), Read(OLD_TOC)
	for _, field in ipairs({ "SavedVariables", "Interface" }) do
		local pattern = "## " .. field .. ":%s*([^\r\n]+)"
		lu.assertNotNil(old:match(pattern))
		lu.assertEquals(old:match(pattern), new:match(pattern))
	end
end

function TestOldSettings:testLoadsOnlyWhenAsked()
	lu.assertStrContains(Read(OLD_TOC), "## LoadOnDemand: 1")
end

function TestOldSettings:testIsPackagedUnderTheOldName()
	lu.assertEquals(Read(".pkgmeta"):match("OvershieldsReforged/OldSettings:%s*(%S+)"), "Overshields_Reforged")
	Read("OldSettings/" .. Read(OLD_TOC):match("\n([%w_]+%.lua)"))
end
