--- Tests for the options window.

local lu = require("luaunit")
local client = require("client")
local Widgets = require("widgets")

TestWindow = {}
local Window = TestWindow

function Window:setUp()
	self.client = client.New()
	self.ns = self.client.LogIn()
	self.settings = self.ns.Settings
end

function Window:tearDown()
	OvershieldsReforgedDB = nil
end

function Window:Open()
	self.ns.Window.Open()
	self.window = OvershieldsReforgedWindow
	return self.window
end

--- Calls `visit` for every visible region in a frame.
local function Visit(frame, visit)
	for _, child in ipairs(frame.children or {}) do
		if child.shown then
			visit(child)
			Visit(child, visit)
		end
	end
end

local function FindAll(window, matches)
	local found = {}
	Visit(window, function(region)
		if matches(region) then
			found[#found + 1] = region
		end
	end)
	return found
end

function Window:Button(text)
	return FindAll(self.window, function(region)
		return region.kind == "Button" and region.label and region.label:GetText() == text
	end)[1]
end

function Window:Checkbox(text)
	return FindAll(self.window, function(region)
		return region.kind == "CheckButton" and region.Text:GetText() == text
	end)[1]
end

--- The dropdowns in the order they were created. The first is for profiles.
function Window:Dropdown(index)
	return self.window.dropdowns[index]
end

function Window:Gear()
	return FindAll(self.window, function(region)
		return region.isGear
	end)[1]
end

function Window:testIsCreatedWhenItIsOpened()
	local before = #self.client.frames
	lu.assertTrue(before < 10)

	self:Open()

	lu.assertTrue(self.window:IsVisible())
	lu.assertTrue(#self.client.frames > before)
end

function Window:testEscapeClosesIt()
	self:Open()

	lu.assertEquals(UISpecialFrames, { "OvershieldsReforgedWindow" })
end

function Window:testShowsTheIconInTheCorner()
	self:Open()

	local icons = FindAll(self.window, function(region)
		return region.texture == "Interface\\AddOns\\OvershieldsReforged\\icon.tga"
	end)
	lu.assertEquals(#icons, 1)
	local x, y, width, height = Widgets.Rect(icons[1])
	local left, bottom, portraitWidth, portraitHeight = Widgets.Rect(self.window:GetPortrait())
	lu.assertTrue(x > left and x + width < left + portraitWidth)
	lu.assertTrue(y > bottom and y + height < bottom + portraitHeight)
end

function Window:testOpensTheSameWindowAgain()
	self:Open()
	local count = #self.client.frames
	self.ns.Window.Toggle()
	lu.assertFalse(self.window:IsShown())

	self.ns.Window.Toggle()

	lu.assertTrue(self.window:IsShown())
	lu.assertEquals(#self.client.frames, count)
end

function Window:testDropdownsShowTheSettings()
	self.settings.Set("anchorModeShielded", "health_left")
	self:Open()

	local texts = {}
	for index, dropdown in ipairs(self.window.dropdowns) do
		texts[index] = dropdown.Text:GetText():gsub("^|T.-|t ", "")
	end
	lu.assertEquals(texts, {
		"Default", -- profile
		"Default",
		"Default",
		"Default",
		"Default",
		"Over Health",
		"From the Right",
		"Default",
		"Short (58K)",
		"Right",
	})
end

function Window:testTheAmountHasOptionsWhileItIsShown()
	self:Open()
	lu.assertFalse(self:Dropdown(9):IsVisible())
	lu.assertFalse(self:Dropdown(10):IsVisible())

	self:Checkbox("Shield Amount"):PlayerClicks()
	self:Dropdown(9):PlayerPicks("Full (58,390)")
	self:Dropdown(10):PlayerPicks("Bottom Left")

	lu.assertEquals(self.settings.profile.amountFormat, "full")
	lu.assertEquals(self.settings.profile.amountPosition, "BOTTOMLEFT")
	Widgets.Fire(self:Dropdown(9), "OnEnter")
	lu.assertEquals(GameTooltip.lines, { "Number Format" })

	self:Checkbox("Shield Amount"):PlayerClicks()
	lu.assertFalse(self:Dropdown(9):IsVisible())
end

function Window:testDropdownsChangeTheSettings()
	self:Open()

	self:Dropdown(2):PlayerPicks("Flat")
	self:Dropdown(3):PlayerPicks("Smooth")
	self:Dropdown(4):PlayerPicks("None")
	self:Dropdown(6):PlayerPicks("From the Left")
	self:Dropdown(7):PlayerPicks("After Health")
	self:Dropdown(8):PlayerPicks("Insanity")

	local profile = self.settings.profile
	lu.assertEquals(profile.absorbTexture, "Interface\\Buttons\\WHITE8X8")
	lu.assertEquals(profile.overAbsorbTexture, "Interface\\TargetingFrame\\UI-StatusBar")
	lu.assertEquals(profile.overlayTexture, "none")
	lu.assertEquals(profile.anchorModeShielded, "frame_left")
	lu.assertEquals(profile.anchorModeOvershielded, "health_right")
	lu.assertEquals(profile.overAbsorbGlowTexture, "Insanity-Spark")
	lu.assertEquals(self:Dropdown(6).Text:GetText(), "From the Left")
end

function Window:testATextureThatIsNoLongerOfferedIsCalledOther()
	self.settings.Set("absorbTexture", "Interface\\AddOns\\Gone\\bar")

	self:Open()

	lu.assertEquals(self:Dropdown(2).Text:GetText(), "Other")
end

function Window:testCheckboxesChangeTheSettings()
	self:Open()
	for text, key in pairs({
		["Shield Amount"] = "showAmount",
		Raid = "enableRaid",
		Group = "enableParty",
		Pets = "enablePets",
	}) do
		local before = self.settings.profile[key]
		lu.assertEquals(self:Checkbox(text):GetChecked(), before)

		self:Checkbox(text):PlayerClicks()

		lu.assertEquals(self.settings.profile[key], not before)
	end
end

function Window:testSameLookTurnsOffTheLookOfOvershields()
	self:Open()

	self:Checkbox("Same Look for Both"):PlayerClicks()

	local isEnabled = {}
	for index, dropdown in ipairs(self.window.dropdowns) do
		isEnabled[index] = dropdown:IsEnabled()
	end
	-- Profile, then for each row the shield and the overshield: bar, pattern, position. Then the glow and the amount.
	lu.assertEquals(isEnabled, { true, true, false, true, false, true, true, true, true, true })
end

local function Swatch(window, key)
	for swatch, colorKey in pairs(window.swatches) do
		if colorKey == key then
			return swatch
		end
	end
end

function Window:testPicksAColor()
	self:Open()
	local picker, swatch = self.client.colorPicker, Swatch(self.window, "absorbColor")

	swatch:PlayerClicks()
	lu.assertEquals(self.settings.profile.absorbColor, { r = 1, g = 1, b = 1, a = 0.75 }, "opening it changes nothing")
	picker.r, picker.g, picker.b, picker.alpha = 0, 0.5, 1, 0.9
	picker.info.swatchFunc()

	lu.assertEquals(self.settings.profile.absorbColor, { r = 0, g = 0.5, b = 1, a = 0.9 })
	lu.assertEquals(swatch.color.color, { 0, 0.5, 1, 1 })

	picker.info.cancelFunc()
	lu.assertEquals(self.settings.profile.absorbColor, { r = 1, g = 1, b = 1, a = 0.75 })
end

function Window:testProfiles()
	self:Open()

	self:Dropdown(1):PlayerPicks("New Profile")
	self.client.Accept("Default")
	lu.assertNotNil(self.client.popup, "the name is taken, so the question stays open")
	self.client.Accept("Healer")
	lu.assertNil(self.client.popup)
	lu.assertEquals(self:Dropdown(1).Text:GetText(), "Healer")

	self.settings.Set("showAmount", true)
	self:Dropdown(1):PlayerPicks("Default")
	lu.assertFalse(self:Checkbox("Shield Amount"):GetChecked())

	self:Dropdown(1):PlayerPicks("Copy From", "Healer")
	lu.assertEquals(self.client.popup.text, 'Replace the settings of "Default" with those of "Healer"?')
	self.client.Accept()
	lu.assertTrue(self:Checkbox("Shield Amount"):GetChecked())

	self:Dropdown(1):PlayerPicks("Delete", "Healer")
	lu.assertEquals(self.client.popup.text, 'Delete the profile "Healer"?')
	self.client.Accept()
	lu.assertEquals(self.settings.ProfileNames(), { "Default" })
end

function Window:testResetLookAsksFirst()
	self:Open()
	self:Dropdown(6):PlayerPicks("From the Left")

	self:Button("Reset Look"):PlayerClicks()
	lu.assertEquals(self.settings.profile.anchorModeShielded, "frame_left")
	self.client.Accept()

	lu.assertEquals(self:Dropdown(6).Text:GetText(), "After Health")
end

function Window:testBlending()
	self:Open()

	self:Gear():PlayerPicks("Overshield Glow", "Normal")

	lu.assertEquals(self.settings.profile.overAbsorbGlowBlendMode, "BLEND")
end

function Window:testWarnsIfTheGameShowsNoShields()
	self.client.showsIncomingHeals = false
	self:Open()
	lu.assertTrue(self.window.warning:IsVisible())

	self.client.showsIncomingHeals = true
	self.ns.Window.Toggle()
	self:Open()
	lu.assertFalse(self.window.warning:IsVisible())
end

function Window:testThePreviewUsesTheSettings()
	self:Open()
	local function Shields()
		return FindAll(self.window, function(region)
			return region.kind == "StatusBar" and region.parent.kind == "StatusBar"
		end)
	end
	local function Part(bar) -- where the shield is within the health bar
		local left, _, width = Widgets.Rect(bar:GetStatusBarTexture())
		local start, _, whole = Widgets.Rect(bar.parent)
		return math.floor((left - start) / whole * 100 + 0.5), math.floor((left + width - start) / whole * 100 + 0.5)
	end

	lu.assertEquals(#Shields(), 3)
	lu.assertEquals({ Part(Shields()[1]) }, { 60, 82 })
	lu.assertEquals({ Part(Shields()[2]) }, { 52, 100 })
	lu.assertEquals({ Part(Shields()[3]) }, { 65, 100 })

	self:Dropdown(6):PlayerPicks("Over Health")
	lu.assertEquals({ Part(Shields()[1]) }, { 38, 60 })
end

function Window:testResizesAroundItsCenter()
	self:Open()
	local slider = self:Gear():PlayerOpens()
	lu.assertEquals(slider.topText, "Size: 100%")

	slider:PlayerSlides(120)

	lu.assertEquals(slider.topText, "Size: 120%")
	lu.assertEquals(self.settings.window.size, 120)
	lu.assertEquals(self.window:GetScale(), 1.2)
	local x, y = self.window:GetCenter()
	lu.assertAlmostEquals(x * 1.2, 960, 0.01)
	lu.assertAlmostEquals(y * 1.2, 540, 0.01)
end

function Window:testTheMenuStaysInPlaceWhileTheWindowIsResized()
	self:Open()
	local slider = self:Gear():PlayerOpens()
	local spot = self:Gear().menuAnchor.relativeTo
	local before = { Widgets.Rect(spot) }
	lu.assertEquals(before, { Widgets.Rect(self:Gear()) })

	slider:PlayerSlides(140)
	lu.assertEquals({ Widgets.Rect(spot) }, before)
	self:Gear():PlayerCloses()

	self:Gear():PlayerOpens()
	local gear = { Widgets.Rect(self:Gear()) }
	for index, value in ipairs({ Widgets.Rect(spot) }) do
		lu.assertAlmostEquals(value, gear[index], 0.01)
	end
end

function Window:testTheSizeIsKept()
	self:Open()
	self:Gear():PlayerOpens():PlayerSlides(1000)
	self:Gear():PlayerCloses()

	self.ns.Window.Toggle()
	self:Open()

	lu.assertEquals(self.window:GetScale(), 1.4)
	lu.assertEquals(self:Gear():PlayerOpens().topText, "Size: 140%")
end

function Window:testUsesTheSavedSizeAfterLoggingIn()
	-- 8.0.0 also saved a look, which doesn't exist anymore.
	OvershieldsReforgedDB = { window = { look = "camelot", size = 120 } }
	self.client = client.New()
	self.ns = self.client.LogIn()

	self:Open()

	lu.assertEquals(self.window:GetScale(), 1.2)
end

--- Moves the window with the mouse.
function Window:Drag(left, top)
	Widgets.Fire(self.window, "OnDragStart", "LeftButton")
	if self.window.isMoving then
		self.window:ClearAllPoints()
		self.window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	end
	Widgets.Fire(self.window, "OnDragStop")
end

function Window:Reopen()
	self.ns.Window.Toggle()
	self:Open()
	return { math.floor(self.window:GetLeft() + 0.5), math.floor(self.window:GetTop() + 0.5) }
end

function Window:testOpensInTheCenterUnlessItRemembersItsPosition()
	self:Open()
	local center = { math.floor(self.window:GetLeft() + 0.5), math.floor(self.window:GetTop() + 0.5) }
	self:Drag(100, 600)
	lu.assertFalse(self.window.isUserPlaced)
	lu.assertEquals(self:Reopen(), center)

	self:Gear():PlayerPicks("Remember Position")
	self:Drag(100, 600)
	lu.assertEquals(self:Reopen(), { 100, 600 })

	self:Gear():PlayerPicks("Remember Position")
	lu.assertEquals(self:Reopen(), center)
end

function Window:testALockedWindowStaysInPlace()
	self:Open()
	self:Drag(100, 600)
	self:Gear():PlayerPicks("Lock Position")

	self:Drag(300, 700)

	lu.assertEquals(self:Reopen(), { 100, 600 })
end

function Window:testNothingOverlapsOrLeavesTheWindow()
	self.client.showsIncomingHeals = false -- with the warning
	self.settings.Set("showAmount", true)
	self:Open()
	local left, bottom, width, height = Widgets.Rect(self.window)
	local controls = FindAll(self.window, function(region)
		return region.parent == self.window
			and (
				region.kind == "FontString"
				or region.kind == "DropdownButton"
				or region.kind == "CheckButton"
				or region.isInset
				or region.kind == "Button"
			)
	end)
	lu.assertTrue(#controls > 25)

	local boxes = {}
	for index, control in ipairs(controls) do
		local x, y, w, h = Widgets.Rect(control)
		local name = control.kind .. " " .. tostring(control.text or control.Text and control.Text:GetText() or index)
		if control.kind == "CheckButton" then
			w = w + control.Text:GetStringWidth()
		end
		lu.assertTrue(x >= left and x + w <= left + width + 2 and y >= bottom and y + h <= bottom + height + 2, name)
		for _, box in ipairs(boxes) do
			local isApart = x >= box[1] + box[3] or box[1] >= x + w or y >= box[2] + box[4] or box[2] >= y + h
			lu.assertTrue(isApart, name .. " overlaps " .. box[5])
		end
		boxes[index] = { x, y, w, h, name }
	end
end
