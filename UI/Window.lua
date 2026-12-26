local _, ns = ...

--- The options window. It is created when it is first opened.

local Window = {}
ns.Window = Window

local L = ns.L
local Controls, Menus, Settings, Textures = ns.Controls, ns.Menus, ns.Settings, ns.Textures

local NAME = "OvershieldsReforgedWindow"

local WIDTH, HEIGHT = 560, 432
local MARGIN = 20
local PREVIEW_HEIGHT = 96
local ROW_HEIGHT = 32
local LABEL_WIDTH = 72
local COLUMN_WIDTH = 214
local OVERSHIELD_LEFT = WIDTH - MARGIN - COLUMN_WIDTH

local current -- the window, once it was opened

local function NewText(parent, font, x, y, text)
	local fontString = parent:CreateFontString(nil, "ARTWORK", font)
	fontString:SetPoint("TOPLEFT", x, y)
	fontString:SetJustifyH("LEFT")
	fontString:SetText(text)
	return fontString
end

local function AddTooltip(control, title, text)
	control:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title)
		if text then
			GameTooltip:AddLine(text, 1, 1, 1, true)
		end
		GameTooltip:Show()
	end)
	control:HookScript("OnLeave", GameTooltip_Hide)
end

--- Lets the player pick the color stored under `key`. The frames change along with the color picker.
local function PickColor(key)
	local before = CopyTable(Settings.profile[key])
	-- The color picker reports a change before it is open, with the opacity of the color that was picked before.
	local isOpen = false
	local function SetColor(color)
		if isOpen then
			Settings.Set(key, color)
		end
	end
	local function OnPicked()
		local r, g, b = ColorPickerFrame:GetColorRGB()
		SetColor({ r = r, g = g, b = b, a = ColorPickerFrame:GetColorAlpha() })
	end
	ColorPickerFrame:SetupColorPickerAndShow({
		r = before.r,
		g = before.g,
		b = before.b,
		opacity = before.a,
		hasOpacity = true,
		swatchFunc = OnPicked,
		opacityFunc = OnPicked,
		cancelFunc = function()
			SetColor(before)
		end,
	})
	isOpen = true
end

--- Adds the controls between the preview and the line: a column for shields and one for overshields.
local function AddLooks(window, top)
	local overshieldOnly = {} -- what "Same Look for Both" turns off

	local function AddChoice(x, row, colorKey, build)
		local dropdown = Controls.NewDropdown(window, build)
		local y = top - 20 - (row - 1) * ROW_HEIGHT
		if colorKey then
			local swatch = Controls.NewSwatch(window, function()
				PickColor(colorKey)
			end)
			swatch:SetPoint("TOPLEFT", x, y - 1)
			window.swatches[swatch] = colorKey
			window.isColor[colorKey] = true
			dropdown:SetPoint("TOPLEFT", x + 34, y)
			dropdown:SetWidth(COLUMN_WIDTH - 34)
			if x == OVERSHIELD_LEFT and row < 3 then
				overshieldOnly[#overshieldOnly + 1] = swatch
				overshieldOnly[#overshieldOnly + 1] = dropdown
			end
		else
			dropdown:SetPoint("TOPLEFT", x, y)
			dropdown:SetWidth(COLUMN_WIDTH)
		end
		window.dropdowns[#window.dropdowns + 1] = dropdown
	end

	local left, right = MARGIN + LABEL_WIDTH, OVERSHIELD_LEFT
	NewText(window, "GameFontNormal", left, top, L.SHIELD)
	NewText(window, "GameFontNormal", right, top, L.OVERSHIELD)
	for row, label in ipairs({ L.BAR, L.PATTERN, L.POSITION, L.GLOW }) do
		NewText(window, "GameFontNormal", MARGIN, top - 26 - (row - 1) * ROW_HEIGHT, label)
	end
	AddChoice(left, 1, "absorbColor", Menus.Textures("absorbTexture", Textures.Bars))
	AddChoice(right, 1, "overAbsorbColor", Menus.Textures("overAbsorbTexture", Textures.Bars))
	AddChoice(left, 2, "overlayColor", Menus.Textures("overlayTexture", Textures.Patterns))
	AddChoice(right, 2, "overAbsorbOverlayColor", Menus.Textures("overAbsorbOverlayTexture", Textures.Patterns))
	AddChoice(left, 3, nil, Menus.Positions("anchorModeShielded"))
	AddChoice(right, 3, nil, Menus.Positions("anchorModeOvershielded"))
	AddChoice(right, 4, "overAbsorbGlowColor", Menus.Textures("overAbsorbGlowTexture", Textures.Glows))
	return overshieldOnly
end

--- Adds checkboxes next to each other, starting at `x`. `options` is an array of { key, text, tooltip }.
local function AddCheckboxes(window, x, y, options)
	for _, option in ipairs(options) do
		local key, text, tooltip = unpack(option)
		local checkbox = Controls.NewCheckbox(window, text, function(isChecked)
			Settings.Set(key, isChecked)
		end)
		checkbox:SetPoint("LEFT", window, "TOPLEFT", x, y)
		if tooltip then
			AddTooltip(checkbox, text, tooltip)
		end
		window.checkboxes[checkbox] = key
		x = x + checkbox:GetWidth() + checkbox.Text:GetStringWidth() + 22
	end
end

--- Adds the format and the position of the shield amount at the right edge. They are hidden while it is turned off.
local function AddAmountOptions(window, y)
	local position = Controls.NewDropdown(window, Menus.AmountPositions)
	position:SetWidth(110)
	position:SetPoint("RIGHT", window, "TOPRIGHT", -MARGIN, y)
	AddTooltip(position, L.AMOUNT_POSITION)
	local format = Controls.NewDropdown(window, Menus.AmountFormats)
	format:SetWidth(118)
	format:SetPoint("RIGHT", position, "LEFT", -6, 0)
	AddTooltip(format, L.AMOUNT_FORMAT)
	window.amountOnly = { format, position }
	for _, dropdown in ipairs(window.amountOnly) do
		window.dropdowns[#window.dropdowns + 1] = dropdown
	end
end

--- Shows the current settings. `changed` is the key of the only setting that changed, if known.
local function Refresh(window, changed)
	local profile = Settings.profile
	window.DrawPreview()
	for swatch, key in pairs(window.swatches) do
		swatch:SetColor(profile[key])
	end
	if changed and window.isColor[changed] then
		return -- the color picker reports many changes in a short time
	end
	for _, dropdown in ipairs(window.dropdowns) do
		dropdown:GenerateMenu() -- updates the text
	end
	for checkbox, key in pairs(window.checkboxes) do
		checkbox:SetChecked(profile[key])
	end
	for _, control in ipairs(window.overshieldOnly) do
		control:SetEnabled(not profile.sameLook)
		control:SetAlpha(profile.sameLook and 0.4 or 1)
	end
	for _, control in ipairs(window.amountOnly) do
		control:SetShown(profile.showAmount)
	end
	window.warning:SetShown(not C_CVar.GetCVarBool("raidFramesDisplayIncomingHeals"))
end

-------------------------------------------------------------------------------
-- Position and size
-------------------------------------------------------------------------------

local function KeepsPosition()
	return Settings.window.rememberPosition or Settings.window.lockPosition
end

local function SavePosition(window)
	local left, top, scale = window:GetLeft(), window:GetTop(), window:GetScale()
	if left and top then
		Settings.window.position = { left = left * scale, top = top * scale }
	end
end

--- Puts a window where the player left it, or in the center.
local function Place(window)
	local position, scale = Settings.window.position, window:GetScale()
	window:ClearAllPoints()
	if position and KeepsPosition() then
		window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", position.left / scale, position.top / scale)
	else
		window:SetPoint("CENTER")
	end
end

--- Changes the size around the center of the window.
local function Resize(window, percent)
	local old, new = window:GetScale(), percent / 100
	local x, y = window:GetCenter()
	window:SetScale(new)
	if x and y then
		window:ClearAllPoints()
		window:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * old / new, y * old / new)
	end
end

local function MakeMovable(window)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", function(self)
		if not Settings.window.lockPosition then
			self:StartMoving()
		end
	end)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetUserPlaced(false) -- otherwise the game may restore the position by itself
		if KeepsPosition() then
			SavePosition(self)
		end
	end)
end

-------------------------------------------------------------------------------
-- Opening
-------------------------------------------------------------------------------

--- Called after a change in the gear menu.
local function OnWindowOption(key)
	if key == "size" then
		Resize(current, Settings.window.size)
	end
	if KeepsPosition() then
		SavePosition(current)
	else
		Settings.window.position = nil
	end
end

--- Puts the addon's icon on a dark circle in the corner of the window.
local function AddLogo(window)
	window:SetPortraitToAsset("Interface\\Buttons\\WHITE8X8")
	window:GetPortrait():SetVertexColor(0.05, 0.08, 0.12)
	local icon = window.PortraitContainer:CreateTexture(nil, "OVERLAY", nil, 1)
	icon:SetTexture("Interface\\AddOns\\OvershieldsReforged\\icon.tga")
	icon:SetSize(48, 48)
	icon:SetPoint("CENTER", window:GetPortrait(), 0, 1)
end

local function CreateWindow()
	local window = CreateFrame("Frame", NAME, UIParent, "PortraitFrameTemplate")
	window:Hide()
	window:SetTitle(L.TITLE)
	AddLogo(window)
	window:SetSize(WIDTH, HEIGHT)
	window:SetFrameStrata("HIGH") -- so that it opens on top of the game's options
	window:SetToplevel(true)
	MakeMovable(window)
	table.insert(UISpecialFrames, NAME) -- lets Escape close the window
	window.swatches, window.isColor, window.dropdowns, window.checkboxes = {}, {}, {}, {}

	local gear = Controls.NewGear(window, Menus.Options(OnWindowOption))
	gear:SetPoint("TOPRIGHT", -MARGIN, -41)
	local profiles = Controls.NewDropdown(window, Menus.Profiles)
	profiles:SetWidth(170)
	profiles:SetPoint("RIGHT", gear, "LEFT", -10, 0)
	window.dropdowns[1] = profiles
	local profileLabel = window:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	profileLabel:SetPoint("RIGHT", profiles, "LEFT", -8, 0)
	profileLabel:SetText(L.PROFILE)

	local box = CreateFrame("Frame", nil, window, "InsetFrameTemplate")
	box:SetPoint("TOPLEFT", MARGIN, -72)
	box:SetSize(WIDTH - MARGIN * 2, PREVIEW_HEIGHT)
	window.DrawPreview = ns.Preview.Fill(box, WIDTH - MARGIN * 2, PREVIEW_HEIGHT)

	window.overshieldOnly = AddLooks(window, -72 - PREVIEW_HEIGHT - 14)

	local line = window:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 1, 1, 0.15)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", MARGIN, -337)
	line:SetPoint("TOPRIGHT", -MARGIN, -337)
	AddCheckboxes(window, MARGIN, -357, {
		{ "sameLook", L.SAME_LOOK },
		{ "showAmount", L.SHOW_AMOUNT },
	})
	AddAmountOptions(window, -357)
	local showOn = NewText(window, "GameFontNormal", 0, 0, L.SHOW_ON)
	showOn:ClearAllPoints()
	showOn:SetPoint("LEFT", window, "TOPLEFT", MARGIN, -389)
	AddCheckboxes(window, MARGIN + LABEL_WIDTH, -389, {
		{ "enableRaid", L.RAID },
		{ "enableParty", L.GROUP, L.GROUP_TOOLTIP },
		{ "enablePets", L.PETS },
	})
	local reset = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	reset:SetText(L.RESET_LOOK)
	reset:SetScript("OnClick", function()
		Menus.Confirm(L.CONFIRM_RESET_LOOK, Settings.ResetLook)
	end)
	reset:SetSize(110, 22)
	reset:SetPoint("RIGHT", window, "TOPRIGHT", -MARGIN, -389)

	window.warning = window:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
	window.warning:SetPoint("BOTTOM", 0, 14)
	window.warning:SetText(L.NO_SHIELDS)

	window:HookScript("OnShow", function(self)
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
		Refresh(self)
	end)
	window:HookScript("OnHide", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
	end)
	return window
end

local function OpenWindow()
	current = current or CreateWindow()
	current:SetScale(Settings.window.size / 100)
	Place(current)
	current:Show()
end

function Window.Toggle()
	if current and current:IsShown() then
		current:Hide()
	else
		OpenWindow()
	end
end

function Window.Open()
	if not current or not current:IsShown() then
		OpenWindow()
	end
	current:Raise()
end

Settings.OnChange(function(key)
	if current and current:IsShown() then
		Refresh(current, key)
	end
end)
