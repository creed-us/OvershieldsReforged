local _, ns = ...

--- The controls of the options window in two looks: Retail, from the game's own templates, and Camelot, the look of
-- World of Warcraft: Forever, with the addon's own artwork.
--
-- Both looks have the same functions:
--   NewWindow(name)                      a hidden window with a title, the logo and a close button
--   NewButton(parent, text, onClick)
--   NewCheckbox(parent, text, onClick)   calls onClick(isChecked)
--   NewDropdown(parent, build)           calls build(root) whenever it needs its menu or its text
--   NewGear(parent, build)
--   NewSwatch(parent, onClick)           a button that shows a color; see SetColor
--   NewBox(parent)                       a dark, sunken area
--   NewLine(parent)                      a separator

local MEDIA = "Interface\\AddOns\\OvershieldsReforged\\Media\\"
local LOGO = MEDIA .. "Logo.tga"

local Shared, Retail, Camelot = {}, {}, {}
ns.Looks = { retail = Retail, camelot = Camelot }
ns.LookOrder = { "retail", "camelot" }

local L = ns.L

-------------------------------------------------------------------------------
-- Shared
-------------------------------------------------------------------------------

function Shared.NewGear(parent, build)
	local gear = CreateFrame("DropdownButton", nil, parent, "UIPanelIconDropdownButtonTemplate")
	-- The menu has the slider for the size of the window. It belongs to a spot on the screen instead of the gear, so that
	-- it doesn't move along while the window is resized.
	local spot = CreateFrame("Frame", nil, UIParent)
	gear:SetMenuAnchor(
		AnchorUtil.CreateAnchor(gear.menuPoint, spot, gear.menuRelativePoint, gear.menuPointX, gear.menuPointY)
	)
	gear:SetupMenu(function(_, root) -- also called whenever the menu is opened
		local left, top = gear:GetLeft(), gear:GetTop()
		if left and top then
			local scale = gear:GetEffectiveScale() / UIParent:GetEffectiveScale()
			spot:SetSize(gear:GetWidth() * scale, gear:GetHeight() * scale)
			spot:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * scale, top * scale)
		end
		build(root)
	end)
	gear:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L.OPTIONS)
		GameTooltip:Show()
	end)
	gear:SetScript("OnLeave", GameTooltip_Hide)
	return gear
end

function Shared.NewDropdown(parent, build)
	local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dropdown:SetDefaultText(L.OTHER)
	dropdown:SetupMenu(function(_, root)
		build(root)
	end)
	return dropdown
end

--- Puts the text next to a checkbox and makes it clickable.
local function SetCheckboxText(checkbox, text, onClick)
	checkbox.Text:SetFontObject("GameFontHighlight")
	checkbox.Text:SetText(text)
	checkbox:SetHitRectInsets(0, -checkbox.Text:GetStringWidth() - 4, 0, 0)
	checkbox:SetScript("OnClick", function(self)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		onClick(self:GetChecked())
	end)
end

local function NewSwatchButton(parent, onClick)
	local swatch = CreateFrame("Button", nil, parent)
	swatch:SetSize(28, 22)
	swatch:SetScript("OnClick", onClick)
	swatch.color = swatch:CreateTexture(nil, "ARTWORK")
	function swatch:SetColor(color)
		self.color:SetColorTexture(color.r, color.g, color.b)
	end
	return swatch
end

-------------------------------------------------------------------------------
-- Retail
-------------------------------------------------------------------------------

Retail.NewGear = Shared.NewGear
Retail.NewDropdown = Shared.NewDropdown

function Retail.NewWindow(name)
	local window = CreateFrame("Frame", name, UIParent, "PortraitFrameTemplate")
	window:Hide()
	window:SetTitle(L.TITLE)
	window:SetPortraitToAsset(LOGO)
	return window
end

function Retail.NewButton(parent, text, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

function Retail.NewCheckbox(parent, text, onClick)
	local checkbox = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	checkbox:SetSize(26, 26)
	SetCheckboxText(checkbox, text, onClick)
	return checkbox
end

function Retail.NewSwatch(parent, onClick)
	local swatch = NewSwatchButton(parent, onClick)
	local border = swatch:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(0.55, 0.55, 0.55)
	swatch.color:SetPoint("TOPLEFT", 2, -2)
	swatch.color:SetPoint("BOTTOMRIGHT", -2, 2)
	return swatch
end

function Retail.NewBox(parent)
	return CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
end

function Retail.NewLine(parent)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 1, 1, 0.15)
	line:SetHeight(1)
	return line
end

-------------------------------------------------------------------------------
-- Camelot
-------------------------------------------------------------------------------

local BRONZE = { 0.62, 0.45, 0.24 }

--- Creates a texture whose edges keep their size when it is stretched.
local function NewSliced(parent, layer, file, margin)
	local texture = parent:CreateTexture(nil, layer)
	texture:SetTexture(MEDIA .. file)
	texture:SetTextureSliceMargins(margin, margin, margin, margin)
	texture:SetAllPoints()
	return texture
end

--- Makes a button brighter while the mouse is on it.
local function AddHighlight(button, file, margin)
	local highlight = NewSliced(button, "HIGHLIGHT", file, margin)
	highlight:SetBlendMode("ADD")
	highlight:SetAlpha(0.35)
end

--- The background of menus.
local CamelotMenu = CreateFromMixins(MenuStyle1Mixin)

function CamelotMenu:Generate()
	local border = self:AttachTexture()
	border:SetDrawLayer("BACKGROUND", 0)
	border:SetPoint("TOPLEFT", -4, 2)
	border:SetPoint("BOTTOMRIGHT", 4, 4)
	border:SetColorTexture(unpack(BRONZE))
	local background = self:AttachTexture()
	background:SetDrawLayer("BACKGROUND", 1)
	background:SetPoint("TOPLEFT", border, "TOPLEFT", 1, -1)
	background:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -1, 1)
	background:SetColorTexture(0.1, 0.085, 0.07)
end

function Camelot.NewGear(parent, build)
	local gear = Shared.NewGear(parent, build)
	gear.menuMixin = CamelotMenu
	return gear
end

function Camelot.NewDropdown(parent, build)
	local dropdown = Shared.NewDropdown(parent, build)
	dropdown.menuMixin = CamelotMenu
	-- The template changes the picture of its arrow, but neither shows nor hides it.
	dropdown.Background:Hide()
	dropdown.Arrow:SetAlpha(0)
	NewSliced(dropdown, "BACKGROUND", "Box.tga", 8)
	AddHighlight(dropdown, "Box.tga", 8)
	local arrow = dropdown:CreateTexture(nil, "ARTWORK")
	arrow:SetTexture(MEDIA .. "Arrow.tga")
	arrow:SetSize(21, 21)
	arrow:SetPoint("RIGHT", -2, 0)
	return dropdown
end

local function AddPortrait(window)
	local portrait = CreateFrame("Frame", nil, window)
	portrait:SetFrameLevel(window:GetFrameLevel() + 20)
	portrait:SetSize(68, 68)
	portrait:SetPoint("TOPLEFT", -12, 14)
	local logo = portrait:CreateTexture(nil, "BACKGROUND")
	logo:SetTexture(LOGO)
	logo:SetPoint("TOPLEFT", 4, -4)
	logo:SetPoint("BOTTOMRIGHT", -4, 4)
	-- The file has the ring's top left quarter.
	for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		local quarter = portrait:CreateTexture(nil, "ARTWORK")
		quarter:SetTexture(MEDIA .. "Ring.tga")
		quarter:SetSize(34, 34)
		quarter:SetPoint(corner)
		local isRight, isBottom = corner:find("RIGHT") ~= nil, corner:find("BOTTOM") ~= nil
		quarter:SetTexCoord(isRight and 1 or 0, isRight and 0 or 1, isBottom and 1 or 0, isBottom and 0 or 1)
	end
end

function Camelot.NewWindow(name)
	local window = CreateFrame("Frame", name, UIParent)
	window:Hide()
	local background = window:CreateTexture(nil, "BACKGROUND")
	background:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
	background:SetHorizTile(true)
	background:SetVertTile(true)
	background:SetPoint("TOPLEFT", 5, -5)
	background:SetPoint("BOTTOMRIGHT", -5, 5)
	local bar = window:CreateTexture(nil, "BORDER")
	bar:SetColorTexture(0.13, 0.09, 0.06)
	bar:SetPoint("TOPLEFT", 6, -6)
	bar:SetPoint("TOPRIGHT", -6, -6)
	bar:SetHeight(20)
	local line = window:CreateTexture(nil, "BORDER")
	line:SetColorTexture(unpack(BRONZE))
	line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
	line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
	line:SetHeight(2)
	NewSliced(window, "ARTWORK", "Frame.tga", 20)

	local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("CENTER", bar)
	title:SetText(L.TITLE)
	AddPortrait(window)

	local close = CreateFrame("Button", nil, window)
	close:SetSize(26, 26)
	close:SetPoint("TOPRIGHT", 1, 1)
	close:SetNormalTexture(MEDIA .. "Close.tga")
	close:SetHighlightTexture(MEDIA .. "Close.tga", "ADD")
	close:GetHighlightTexture():SetAlpha(0.35)
	close:SetScript("OnClick", function()
		window:Hide()
	end)
	return window
end

function Camelot.NewButton(parent, text, onClick)
	local button = CreateFrame("Button", nil, parent)
	NewSliced(button, "BACKGROUND", "Button.tga", 8)
	AddHighlight(button, "Button.tga", 8)
	button:SetNormalFontObject("GameFontNormal")
	button:SetHighlightFontObject("GameFontHighlight")
	button:SetPushedTextOffset(1, -1)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

function Camelot.NewCheckbox(parent, text, onClick)
	local checkbox = CreateFrame("CheckButton", nil, parent)
	checkbox:SetSize(20, 20)
	NewSliced(checkbox, "BACKGROUND", "Box.tga", 8)
	AddHighlight(checkbox, "Box.tga", 8)
	checkbox:SetCheckedTexture(MEDIA .. "Tick.tga")
	local tick = checkbox:GetCheckedTexture()
	tick:ClearAllPoints()
	tick:SetSize(24, 24)
	tick:SetPoint("CENTER", 2, 2)
	checkbox.Text = checkbox:CreateFontString(nil, "ARTWORK")
	checkbox.Text:SetPoint("LEFT", checkbox, "RIGHT", 6, 0)
	SetCheckboxText(checkbox, text, onClick)
	return checkbox
end

function Camelot.NewSwatch(parent, onClick)
	local swatch = NewSwatchButton(parent, onClick)
	NewSliced(swatch, "BACKGROUND", "Box.tga", 8)
	AddHighlight(swatch, "Box.tga", 8)
	swatch.color:SetPoint("TOPLEFT", 4, -4)
	swatch.color:SetPoint("BOTTOMRIGHT", -4, 4)
	return swatch
end

function Camelot.NewBox(parent)
	local box = CreateFrame("Frame", nil, parent)
	NewSliced(box, "BACKGROUND", "Box.tga", 8)
	return box
end

function Camelot.NewLine(parent)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 0.6)
	line:SetHeight(1)
	return line
end
