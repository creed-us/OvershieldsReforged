local _, ns = ...

--- The controls of the options window that need more than one of the game's templates.

local Controls = {}
ns.Controls = Controls

local L = ns.L

--- A button with a gear. Calls `build(root)` whenever it needs its menu.
function Controls.NewGear(parent, build)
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

--- Calls `build(root)` whenever it needs its menu or its text.
function Controls.NewDropdown(parent, build)
	local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dropdown:SetDefaultText(L.OTHER)
	dropdown:SetupMenu(function(_, root)
		build(root)
	end)
	return dropdown
end

--- A checkbox with a text that can be clicked as well. Calls `onClick(isChecked)`.
function Controls.NewCheckbox(parent, text, onClick)
	local checkbox = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	checkbox:SetSize(26, 26)
	checkbox.Text:SetFontObject("GameFontHighlight")
	checkbox.Text:SetText(text)
	checkbox:SetHitRectInsets(0, -checkbox.Text:GetStringWidth() - 4, 0, 0)
	checkbox:SetScript("OnClick", function(self)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		onClick(self:GetChecked())
	end)
	return checkbox
end

--- A button that shows a color, which is set with `SetColor`.
function Controls.NewSwatch(parent, onClick)
	local swatch = CreateFrame("Button", nil, parent)
	swatch:SetSize(28, 22)
	swatch:SetScript("OnClick", onClick)
	local border = swatch:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(0.55, 0.55, 0.55)
	swatch.color = swatch:CreateTexture(nil, "ARTWORK")
	swatch.color:SetPoint("TOPLEFT", 2, -2)
	swatch.color:SetPoint("BOTTOMRIGHT", -2, 2)
	function swatch:SetColor(color)
		self.color:SetColorTexture(color.r, color.g, color.b)
	end
	return swatch
end
