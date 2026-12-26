local _, ns = ...

--- The options window. It is created when it is first opened, once for each look that is used.

local Window = {}
ns.Window = Window

local L = ns.L
local Menus, Settings, Textures = ns.Menus, ns.Settings, ns.Textures

local WIDTH, HEIGHT = 560, 432
local MARGIN = 20
local PREVIEW_HEIGHT = 96
local ROW_HEIGHT = 32
local LABEL_WIDTH = 72
local COLUMN_WIDTH = 214
local OVERSHIELD_LEFT = WIDTH - MARGIN - COLUMN_WIDTH

local windows = {} -- [look] = window
local current -- the window that was opened last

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
local function AddLooks(window, look, top)
	local overshieldOnly = {} -- what "Same Look for Both" turns off

	local function AddChoice(x, row, colorKey, build)
		local dropdown = look.NewDropdown(window, build)
		local y = top - 20 - (row - 1) * ROW_HEIGHT
		if colorKey then
			local swatch = look.NewSwatch(window, function()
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
local function AddCheckboxes(window, look, x, y, options)
	for _, option in ipairs(options) do
		local key, text, tooltip = unpack(option)
		local checkbox = look.NewCheckbox(window, text, function(isChecked)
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
local function AddAmountOptions(window, look, y)
	local position = look.NewDropdown(window, Menus.AmountPositions)
	position:SetWidth(110)
	position:SetPoint("RIGHT", window, "TOPRIGHT", -MARGIN, y)
	AddTooltip(position, L.AMOUNT_POSITION)
	local format = look.NewDropdown(window, Menus.AmountFormats)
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

local OpenWindow

--- Opens the window in the other look, at the same place.
local function SwitchLook()
	if not current:IsShown() then
		return
	end
	local left, top = current:GetLeft(), current:GetTop()
	current:Hide()
	OpenWindow()
	if left and top then
		current:ClearAllPoints()
		current:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	end
end

--- Called after a change in the gear menu.
local function OnWindowOption(key)
	if key == "look" then
		C_Timer.After(0, SwitchLook) -- the menu belongs to the window and has to close first
	elseif key == "size" then
		Resize(current, Settings.window.size)
	end
	if KeepsPosition() then
		SavePosition(current)
	else
		Settings.window.position = nil
	end
end

local function CreateWindow(lookName)
	local look = ns.Looks[lookName]
	local name = "OvershieldsReforgedWindow_" .. lookName
	local window = look.NewWindow(name)
	window:SetSize(WIDTH, HEIGHT)
	window:SetScale(Settings.window.size / 100)
	window:SetFrameStrata("HIGH") -- so that it opens on top of the game's options
	window:SetToplevel(true)
	MakeMovable(window)
	table.insert(UISpecialFrames, name) -- lets Escape close the window
	window.swatches, window.isColor, window.dropdowns, window.checkboxes = {}, {}, {}, {}

	local gear = look.NewGear(window, Menus.Options(OnWindowOption))
	gear:SetPoint("TOPRIGHT", -MARGIN, -41)
	local profiles = look.NewDropdown(window, Menus.Profiles)
	profiles:SetWidth(170)
	profiles:SetPoint("RIGHT", gear, "LEFT", -10, 0)
	window.dropdowns[1] = profiles
	local profileLabel = window:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	profileLabel:SetPoint("RIGHT", profiles, "LEFT", -8, 0)
	profileLabel:SetText(L.PROFILE)

	local box = look.NewBox(window)
	box:SetPoint("TOPLEFT", MARGIN, -72)
	box:SetSize(WIDTH - MARGIN * 2, PREVIEW_HEIGHT)
	window.DrawPreview = ns.Preview.Fill(box, WIDTH - MARGIN * 2, PREVIEW_HEIGHT)

	window.overshieldOnly = AddLooks(window, look, -72 - PREVIEW_HEIGHT - 14)

	local line = look.NewLine(window)
	line:SetPoint("TOPLEFT", MARGIN, -337)
	line:SetPoint("TOPRIGHT", -MARGIN, -337)
	AddCheckboxes(window, look, MARGIN, -357, {
		{ "sameLook", L.SAME_LOOK },
		{ "showAmount", L.SHOW_AMOUNT },
	})
	AddAmountOptions(window, look, -357)
	local showOn = NewText(window, "GameFontNormal", 0, 0, L.SHOW_ON)
	showOn:ClearAllPoints()
	showOn:SetPoint("LEFT", window, "TOPLEFT", MARGIN, -389)
	AddCheckboxes(window, look, MARGIN + LABEL_WIDTH, -389, {
		{ "enableRaid", L.RAID },
		{ "enableParty", L.GROUP, L.GROUP_TOOLTIP },
		{ "enablePets", L.PETS },
	})
	local reset = look.NewButton(window, L.RESET_LOOK, function()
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

function OpenWindow()
	local look = Settings.window.look
	if not ns.Looks[look] then
		look = ns.WindowDefaults.look
	end
	windows[look] = windows[look] or CreateWindow(look)
	current = windows[look]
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
