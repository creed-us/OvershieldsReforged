--- Tests for the shields on the unit frames. The health bar of each frame is 100 wide and starts at 201, so a part of the
-- health is as wide as its percentage.
--
-- All of them run with readable amounts and with secret ones, as in combat.

local lu = require("luaunit")
local client = require("client")
local Widgets = require("widgets")

local LEFT = 201

local Shields = {}

function Shields:setUp()
	OvershieldsReforgedDB = nil
	self.client = client.New()
	self.client.inCombat = self.inCombat
	self.settings = self.client.LogIn().Settings
	self.frame = self.client.AddUnitFrame(CompactPartyFrame, "party1")
end

function Shields:tearDown()
	OvershieldsReforgedDB = nil
end

--- Changes the unit of a frame, and lets Blizzard update the frame.
function Shields:Give(health, absorb, heals, frame)
	frame = frame or self.frame
	self.client.units[frame.displayedUnit] = { max = 100, health = health, absorb = absorb, heals = heals }
	CompactUnitFrame_UpdateHealPrediction(frame)
end

--- Returns the addon's bar on a frame, if it has one.
local function Bar(frame)
	for _, child in ipairs(frame.healthBar.children) do
		if child.kind == "StatusBar" then
			return child
		end
	end
end

--- Checks where the shield starts and ends, in percent of the health bar.
function Shields:assertShield(from, to, frame)
	local bar = Bar(frame or self.frame)
	lu.assertTrue(bar and bar:IsVisible(), "no shield")
	local left, _, width = Widgets.Rect(bar:GetStatusBarTexture())
	lu.assertAlmostEquals(left - LEFT, from, 0.01)
	lu.assertAlmostEquals(left - LEFT + width, to, 0.01)
end

function Shields:assertNoShield(frame)
	local bar = Bar(frame or self.frame)
	lu.assertFalse(bar ~= nil and bar:IsVisible(), "there is a shield")
end

local BLIZZARD_PARTS = { "totalAbsorb", "totalAbsorbOverlay", "overAbsorbGlow", "TotalAbsorbLeftShadow" }

function Shields:assertBlizzardAlpha(alpha, frame)
	for _, key in ipairs(BLIZZARD_PARTS) do
		lu.assertEquals((frame or self.frame)[key]:GetAlpha(), alpha, key)
	end
end

function Shields:testAfterHealth()
	self:Give(60, 22)

	self:assertShield(60, 82)
end

function Shields:testAfterHealthStartsAfterIncomingHeals()
	self:Give(60, 22, 10)

	self:assertShield(70, 92)
end

function Shields:testAfterHealthEndsAtTheEdgeOfTheFrame()
	self.settings.Set("anchorModeOvershielded", "health_right")

	self:Give(70, 48)

	self:assertShield(70, 100)
end

function Shields:testAfterHealthShowsNothingButTheGlowAtFullHealth()
	self.settings.Set("anchorModeOvershielded", "health_right")
	self:Give(60, 22)

	self:Give(100, 35)

	local _, _, width = Widgets.Rect(Bar(self.frame):GetStatusBarTexture())
	lu.assertEquals(width, 0)
end

function Shields:testOverHealth()
	-- The shield used to be too narrow here, by the part of the health that is missing.
	self.settings.Set("anchorModeShielded", "health_left")

	self:Give(60, 22)

	self:assertShield(38, 60)
end

function Shields:testOverHealthIsNotWiderThanHealth()
	self.settings.Set("anchorModeOvershielded", "health_left")

	self:Give(30, 90)

	self:assertShield(0, 30)
end

function Shields:testFromTheLeft()
	self.settings.Set("anchorModeShielded", "frame_left")

	self:Give(60, 22)

	self:assertShield(0, 22)
end

function Shields:testOvershieldsComeFromTheRight()
	self:Give(70, 48)

	self:assertShield(52, 100)
end

function Shields:testShieldsAtFullHealth()
	self:Give(100, 35)

	self:assertShield(65, 100)
end

function Shields:testTheShieldGoesAway()
	self:Give(60, 22)
	self:Give(60, 0)

	self:assertNoShield()
end

function Shields:testFramesWithoutAShieldGetNoBar()
	self:Give(60, 0)

	lu.assertNil(Bar(self.frame))
	self:assertBlizzardAlpha(1)
end

function Shields:testOvershieldsHaveTheirOwnLook()
	self.settings.Set("absorbColor", { r = 0, g = 0, b = 1, a = 1 })
	self.settings.Set("overAbsorbColor", { r = 1, g = 0, b = 0, a = 0.5 })

	self:Give(60, 22)
	lu.assertEquals(Bar(self.frame):GetStatusBarTexture().vertexColor, { 0, 0, 1, 1 })
	self:Give(60, 80)
	lu.assertEquals(Bar(self.frame):GetStatusBarTexture().vertexColor, { 1, 0, 0, 0.5 })
	self:Give(60, 22)
	lu.assertEquals(Bar(self.frame):GetStatusBarTexture().vertexColor, { 0, 0, 1, 1 })
end

function Shields:testSameLookKeepsThePositionOfOvershields()
	self.settings.Set("absorbColor", { r = 0, g = 0, b = 1, a = 1 })
	self.settings.Set("sameLook", true)

	self:Give(70, 48)

	lu.assertEquals(Bar(self.frame):GetStatusBarTexture().vertexColor, { 0, 0, 1, 1 })
	self:assertShield(52, 100)
end

--- Returns the texture of the addon's glow, or nil if it isn't shown.
local function Glow(frame)
	for _, child in ipairs(Bar(frame).children) do
		if child.kind == "Texture" and child.layer == "ARTWORK" and child:IsVisible() and not child.fillOf then
			return child
		end
	end
end

function Shields:testOnlyOvershieldsGlow()
	self:Give(60, 22)
	lu.assertNil(Glow(self.frame))

	self:Give(60, 80)
	lu.assertNotNil(Glow(self.frame))
end

function Shields:testTheGlowKeepsItsStyle()
	-- Blizzard used to set its own glow again after a change of the unit.
	self.settings.Set("overAbsorbGlowTexture", "Insanity-Spark")
	self.settings.Set("overAbsorbGlowColor", { r = 1, g = 0, b = 1, a = 1 })

	self:Give(60, 80)
	self:Give(60, 22)
	self:Give(60, 90)

	lu.assertEquals(Glow(self.frame).atlas, "Insanity-Spark")
	lu.assertEquals(Glow(self.frame).vertexColor, { 1, 0, 1, 1 })
end

function Shields:testTheGlowCanBeTurnedOff()
	self.settings.Set("overAbsorbGlowTexture", "none")

	self:Give(60, 80)

	lu.assertNil(Glow(self.frame))
end

function Shields:testChangedSettingsKeepTheSide()
	-- Shields used to jump to the default side until the next change of the unit.
	self.settings.Set("anchorModeShielded", "frame_left")
	self:Give(60, 22)

	self.settings.Set("absorbColor", { r = 0, g = 0, b = 1, a = 1 })
	self:assertShield(0, 22)
	self.settings.Set("anchorModeShielded", "health_left")
	self:assertShield(38, 60)
	self.settings.Set("anchorModeShielded", "health_right")
	self:assertShield(60, 82)
end

function Shields:testChangedSettingsReachAllFrames()
	-- Raid groups that are kept apart are frames of their own.
	local group = Widgets.Create("Frame", nil, CompactRaidFrameContainer)
	self.settings.Set("enablePets", true)
	local frames = {
		self.frame,
		self.client.AddUnitFrame(CompactPartyFrame, "partypet1"),
		self.client.AddUnitFrame(CompactRaidFrameContainer, "raid1"),
		self.client.AddUnitFrame(group, "raid2"),
	}
	for _, frame in ipairs(frames) do
		self:Give(60, 22, nil, frame)
	end

	self.settings.Set("anchorModeShielded", "frame_left")

	for _, frame in ipairs(frames) do
		self:assertShield(0, 22, frame)
	end
end

function Shields:testPetsAreLeftAloneByDefault()
	local pet = self.client.AddUnitFrame(CompactPartyFrame, "partypet1")

	self:Give(60, 80, nil, pet)

	lu.assertNil(Bar(pet))
	self:assertBlizzardAlpha(1, pet)
end

function Shields:testTurningFramesOffRestoresBlizzardsShield()
	self:Give(60, 22)
	self:assertBlizzardAlpha(0)

	self.settings.Set("enableParty", false)

	self:assertNoShield()
	self:assertBlizzardAlpha(1)

	self.settings.Set("enableParty", true)

	self:assertShield(60, 82)
	self:assertBlizzardAlpha(0)
end

function Shields:testRaidAndGroupHaveTheirOwnSwitch()
	local raider = self.client.AddUnitFrame(CompactRaidFrameContainer, "raid1")
	self.settings.Set("enableRaid", false)

	self:Give(60, 22)
	self:Give(60, 22, nil, raider)

	self:assertShield(60, 82)
	self:assertNoShield(raider)
end

function Shields:testAPlayerInAVehicleIsNotAPet()
	self.frame.displayedUnit = "partypet1"

	self:Give(60, 22)

	self:assertShield(60, 82)
end

function Shields:testAFrameThatIsGivenToAPetIsReleased()
	self:Give(60, 22)

	self.frame.unit, self.frame.displayedUnit = "partypet1", "partypet1"
	self:Give(60, 22)

	self:assertNoShield()
	self:assertBlizzardAlpha(1)
end

function Shields:testOtherUnitFramesAreLeftAlone()
	-- Nameplates and arena frames are updated by the same function.
	local other = self.client.AddUnitFrame(UIParent, "nameplate1")
	local forbidden = self.client.AddUnitFrame(CompactPartyFrame, "party2")
	forbidden.forbidden = true

	self:Give(60, 80, nil, other)
	self:Give(60, 80, nil, forbidden)

	for _, frame in ipairs({ other, forbidden }) do
		lu.assertNil(Bar(frame))
		self:assertBlizzardAlpha(1, frame)
	end
end

--- Returns the text of the shield amount, or nil if it isn't shown, and the font string.
local function Amount(frame)
	for _, child in ipairs(Bar(frame).children) do
		if child.kind == "FontString" then
			return child:IsVisible() and Widgets.Reveal(child:GetText()) or nil, child
		end
	end
end

function Shields:testShieldAmount()
	self:Give(60, 22000)
	lu.assertNil((Amount(self.frame)))

	self.settings.Set("showAmount", true)
	lu.assertEquals((Amount(self.frame)), "22K")
	self:Give(60, 15000)
	lu.assertEquals((Amount(self.frame)), "15K")
	self.settings.Set("showAmount", false)
	lu.assertNil((Amount(self.frame)))
end

function Shields:testAmountFormats()
	self.settings.Set("showAmount", true)
	local expected = {
		short = { "58K", "198K" },
		auto = { "58,390", "198K" },
		full = { "58,390", "198,000" },
	}
	for format, texts in pairs(expected) do
		self.settings.Set("amountFormat", format)
		self:Give(60, 58390)
		lu.assertEquals((Amount(self.frame)), texts[1], format)
		self:Give(60, 198000)
		lu.assertEquals((Amount(self.frame)), texts[2], format)
	end
end

function Shields:testAmountPositions()
	self.settings.Set("showAmount", true)
	self:Give(60, 58390)
	local barLeft, barBottom, barWidth, barHeight = Widgets.Rect(self.frame.healthBar)

	for _, position in ipairs(self.client.ns.Amount.POSITION_ORDER) do
		self.settings.Set("amountPosition", position)
		local _, text = Amount(self.frame)
		local left, bottom, width, height = Widgets.Rect(text)
		local x, y = left + width / 2 - barLeft, bottom + height / 2 - barBottom
		local side = x < barWidth / 2 - 5 and "LEFT" or x > barWidth / 2 + 5 and "RIGHT" or ""
		local edge = y < barHeight / 2 - 5 and "BOTTOM" or y > barHeight / 2 + 5 and "TOP" or ""
		lu.assertEquals(edge .. side, position == "CENTER" and "" or position)
		lu.assertTrue(left >= barLeft and left + width <= barLeft + barWidth, "it leaves the frame")
	end
end

function Shields:testNamesAndIconsStayOnTop()
	self:Give(60, 80)

	local bar = Bar(self.frame)
	lu.assertEquals(bar:GetFrameLevel(), self.frame.healthBar:GetFrameLevel())
	lu.assertEquals(bar:GetStatusBarTexture().layer, "BORDER")
end

TestShields = Shields
TestShieldsInCombat = { inCombat = true }
for name, method in pairs(Shields) do
	TestShieldsInCombat[name] = method
end
