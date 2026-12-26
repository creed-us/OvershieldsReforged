local _, ns = ...

--- Draws the shield on one unit frame.
--
-- `owner` is a unit frame, or the preview's stand-in for one. It needs `healthBar`, and `totalAbsorb`, Blizzard's own
-- shield. Everything is drawn with the addon's own textures.
--
-- In group content, the game hides health and shield amounts from addons. They can be passed on to a status bar or a
-- text, but not compared or used for calculations. That is why the shield is placed with the help of parts that already
-- have the right size.

local ShieldBar = {}
ShieldBar.__index = ShieldBar
ns.ShieldBar = ShieldBar

-- The settings used for a shield, and for an overshield.
local LOOKS = {
	shield = {
		color = "absorbColor",
		texture = "absorbTexture",
		blend = "absorbBlendMode",
		patternColor = "overlayColor",
		patternTexture = "overlayTexture",
		patternBlend = "overlayBlendMode",
	},
	overshield = {
		color = "overAbsorbColor",
		texture = "overAbsorbTexture",
		blend = "overAbsorbBlendMode",
		patternColor = "overAbsorbOverlayColor",
		patternTexture = "overAbsorbOverlayTexture",
		patternBlend = "overAbsorbOverlayBlendMode",
	},
}

-- For each position: the part of the unit frame that the bar covers, and the side that the shield grows from.
local PLACES = {
	-- Blizzard's shield starts after health and incoming heals, and ends at the edge of the health bar.
	health_right = function(owner)
		return owner.totalAbsorb, "LEFT"
	end,
	health_left = function(owner)
		return owner.healthBar:GetStatusBarTexture(), "RIGHT"
	end,
	frame_left = function(owner)
		return owner.healthBar, "LEFT"
	end,
	frame_right = function(owner)
		return owner.healthBar, "RIGHT"
	end,
}

function ShieldBar.New(owner)
	local healthBar = owner.healthBar
	local bar = CreateFrame("StatusBar", nil, healthBar)
	bar:Hide()
	-- The same level and layers as Blizzard's shields, so that names and icons stay on top.
	bar:SetUsingParentLevel(true)
	bar:SetStatusBarTexture(ns.Defaults.absorbTexture)
	local fill = bar:GetStatusBarTexture()
	fill:SetDrawLayer("BORDER", 5)

	local pattern = bar:CreateTexture(nil, "BORDER", nil, 6)
	pattern:SetAllPoints(fill)

	-- The same place as Blizzard's glow.
	local glow = bar:CreateTexture(nil, "ARTWORK", nil, 2)
	glow:SetPoint("TOPLEFT", healthBar, "TOPRIGHT", -7, 0)
	glow:SetPoint("BOTTOMLEFT", healthBar, "BOTTOMRIGHT", -7, 0)
	glow:SetWidth(16)

	local amount = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmallOutline")
	amount:SetTextColor(1, 1, 1)

	return setmetatable(
		{ owner = owner, bar = bar, fill = fill, pattern = pattern, glow = glow, amount = amount },
		ShieldBar
	)
end

local function Paint(texture, asset, color, blend, repeats)
	local isShown = asset ~= ns.NONE
	texture:SetShown(isShown)
	if isShown then
		texture:SetTexCoord(0, 1, 0, 1) -- an atlas that was shown before had others
		ns.Textures.Apply(texture, asset, repeats)
		texture:SetVertexColor(color.r, color.g, color.b, color.a)
		texture:SetBlendMode(blend)
	end
end

function ShieldBar:Hide()
	self.bar:Hide()
end

--- Makes sure that the next Draw uses the current settings.
function ShieldBar:Invalidate()
	self.state = nil
end

--- Applies the settings for `state`.
function ShieldBar:Style(state, profile)
	local look = LOOKS[profile.sameLook and "shield" or state]
	ns.Textures.Apply(self.fill, profile[look.texture])
	local color = profile[look.color]
	self.fill:SetVertexColor(color.r, color.g, color.b, color.a)
	self.fill:SetBlendMode(profile[look.blend])
	Paint(self.pattern, profile[look.patternTexture], profile[look.patternColor], profile[look.patternBlend], true)
	if state == "overshield" then
		Paint(self.glow, profile.overAbsorbGlowTexture, profile.overAbsorbGlowColor, profile.overAbsorbGlowBlendMode)
	else
		self.glow:Hide()
	end
	self.amount:SetShown(profile.showAmount)
	ns.Amount.Place(self.amount, self.owner.healthBar, profile.amountPosition)

	local position = profile[state == "overshield" and "anchorModeOvershielded" or "anchorModeShielded"]
	local area, side = PLACES[position](self.owner)
	self.bar:SetAllPoints(area)
	self.bar:SetReverseFill(side == "RIGHT")
	self.position = position
end

--- Draws a shield of `absorb`. `state` is "overshield" if health and shield exceed the maximum health, otherwise
-- "shield".
function ShieldBar:Draw(state, profile, absorb)
	if self.state ~= state then
		self.state = state
		self:Style(state, profile)
	end

	local bar, healthBar = self.bar, self.owner.healthBar
	if self.position == "health_right" then
		-- Blizzard's shield already has the right width. It is hidden if there is no missing health.
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(self.owner.totalAbsorb:IsShown() and 1 or 0)
	else
		if self.position == "health_left" then
			bar:SetMinMaxValues(0, healthBar:GetValue()) -- because the bar is only as wide as the current health
		else
			bar:SetMinMaxValues(healthBar:GetMinMaxValues())
		end
		bar:SetValue(absorb)
	end
	if profile.showAmount then
		self.amount:SetText(ns.Amount.Format(absorb, profile.amountFormat))
	end
	bar:Show()
end
