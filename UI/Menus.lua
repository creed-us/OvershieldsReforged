local _, ns = ...

--- The menus of the options window, and the questions they ask.

local Menus = {}
ns.Menus = Menus

local L = ns.L
local Amount, Settings, Textures = ns.Amount, ns.Settings, ns.Textures

local MAX_HEIGHT = 420
local SMALLEST, LARGEST, SIZE_STEP = 80, 140, 5 -- size of the window in percent

-------------------------------------------------------------------------------
-- Questions
-------------------------------------------------------------------------------

StaticPopupDialogs["OVERSHIELDSREFORGED_CONFIRM"] = {
	text = "%s",
	button1 = ACCEPT,
	button2 = CANCEL,
	OnAccept = function(_, action)
		action()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

StaticPopupDialogs["OVERSHIELDSREFORGED_NEW_PROFILE"] = {
	text = L.NAME_PROFILE,
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = true,
	maxLetters = 32,
	OnAccept = function(dialog)
		-- Returning true keeps the question open, so that the name can be changed.
		return not Settings.CreateProfile(dialog:GetEditBox():GetText())
	end,
	EditBoxOnEnterPressed = function(editBox)
		if Settings.CreateProfile(editBox:GetText()) then
			editBox:GetParent():Hide()
		end
	end,
	EditBoxOnEscapePressed = function(editBox)
		editBox:GetParent():Hide()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

--- Asks `question`, and calls `action` if the player accepts.
function Menus.Confirm(question, action)
	StaticPopup_Show("OVERSHIELDSREFORGED_CONFIRM", question, nil, action)
end

-------------------------------------------------------------------------------
-- Menus. Each is a function that adds its entries to `root`.
-------------------------------------------------------------------------------

--- Lets the player choose the value of the setting `key` from `choices`, an array of { value, text }.
local function AddChoices(root, key, choices)
	for _, choice in ipairs(choices) do
		root:CreateRadio(choice[2], function(value)
			return Settings.profile[key] == value
		end, function(value)
			Settings.Set(key, value)
		end, choice[1])
	end
end

--- Returns a menu of textures. `list` returns what to choose from.
function Menus.Textures(key, list)
	return function(root)
		root:SetScrollMode(MAX_HEIGHT)
		local choices = {}
		for index, choice in ipairs(list()) do
			choices[index] = { choice[1], Textures.Label(choice[1], choice[2]) }
		end
		AddChoices(root, key, choices)
	end
end

local function InOrder(order, names)
	local choices = {}
	for index, value in ipairs(order) do
		choices[index] = { value, names[value] }
	end
	return choices
end

function Menus.Positions(key)
	return function(root)
		AddChoices(root, key, InOrder(Textures.POSITION_ORDER, Textures.POSITIONS))
	end
end

function Menus.AmountFormats(root)
	AddChoices(root, "amountFormat", InOrder(Amount.FORMAT_ORDER, Amount.FORMATS))
end

function Menus.AmountPositions(root)
	AddChoices(root, "amountPosition", InOrder(Amount.POSITION_ORDER, Amount.POSITIONS))
end

function Menus.Profiles(root)
	root:SetScrollMode(MAX_HEIGHT)
	local current, others = Settings.ProfileName(), {}
	for _, name in ipairs(Settings.ProfileNames()) do
		if name ~= current then
			others[#others + 1] = name
		end
		root:CreateRadio(name, function()
			return name == Settings.ProfileName()
		end, Settings.UseProfile, name)
	end

	root:CreateDivider()
	root:CreateButton(L.NEW_PROFILE, function()
		StaticPopup_Show("OVERSHIELDSREFORGED_NEW_PROFILE")
	end)
	if #others == 0 then
		return
	end
	local copy, delete = root:CreateButton(L.COPY_FROM), root:CreateButton(L.DELETE_PROFILE)
	for _, name in ipairs(others) do
		copy:CreateButton(name, function()
			Menus.Confirm(L.CONFIRM_COPY:format(current, name), function()
				Settings.CopyProfile(name)
			end)
		end)
		delete:CreateButton(name, function()
			Menus.Confirm(L.CONFIRM_DELETE:format(name), function()
				Settings.DeleteProfile(name)
			end)
		end)
	end
end

--- Adds a slider for the size of the window.
local function AddSizeSlider(root, window, apply)
	local Slider = MinimalSliderWithSteppersMixin
	local function Round(value)
		return math.floor(value + 0.5)
	end

	local slider = root:CreateTemplate("MinimalSliderWithSteppersTemplate")
	slider:AddInitializer(function(frame)
		frame:SetEnabled(true)
		frame:Init(window.size, SMALLEST, LARGEST, (LARGEST - SMALLEST) / SIZE_STEP, {
			[Slider.Label.Top] = function(value)
				return L.WINDOW_SIZE:format(Round(value))
			end,
		})
		frame:RegisterCallback(Slider.Event.OnValueChanged, function(_, value)
			window.size = Round(value)
			apply("size")
		end, Menus)
		return 200, 40
	end)
	-- The game uses the slider again for other menus.
	slider:AddResetter(function(frame)
		frame:UnregisterCallback(Slider.Event.OnValueChanged, Menus)
		frame:Release()
	end)
end

--- The gear menu. `apply()` is called after a change to the window.
function Menus.Options(apply)
	local window = Settings.window

	local function AddRadios(parent, key, values, text)
		for _, value in ipairs(values) do
			parent:CreateRadio(text(value), function()
				return window[key] == value
			end, function()
				window[key] = value
				apply(key)
			end)
		end
	end

	local function AddToggle(root, key, text)
		root:CreateCheckbox(text, function()
			return window[key]
		end, function()
			window[key] = not window[key]
			apply(key)
		end)
	end

	return function(root)
		root:CreateTitle(L.WINDOW)
		AddRadios(root:CreateButton(L.WINDOW_LOOK), "look", ns.LookOrder, function(look)
			return L["LOOK_" .. look]
		end)
		AddSizeSlider(root, window, apply)
		AddToggle(root, "rememberPosition", L.REMEMBER_POSITION)
		AddToggle(root, "lockPosition", L.LOCK_POSITION)

		root:CreateDivider()
		root:CreateTitle(L.BLENDING)
		for _, entry in ipairs({
			{ L.BLENDING_SHIELD_BAR, "absorbBlendMode" },
			{ L.BLENDING_SHIELD_PATTERN, "overlayBlendMode" },
			{ L.BLENDING_OVERSHIELD_BAR, "overAbsorbBlendMode" },
			{ L.BLENDING_OVERSHIELD_PATTERN, "overAbsorbOverlayBlendMode" },
			{ L.BLENDING_GLOW, "overAbsorbGlowBlendMode" },
		}) do
			AddChoices(root:CreateButton(entry[1]), entry[2], InOrder(Textures.BLEND_ORDER, Textures.BLENDS))
		end
	end
end
