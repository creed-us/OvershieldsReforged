local _, ns = ...

--- A replica compact unit frame that the options panel can paint into.
--
-- The point is that it is not a mock. A hand-drawn approximation of a shield bar drifts from
-- the real one within two releases, and a preview that lies is worse than none. So every
-- pixel here is produced by the functions the pipeline itself calls:
--
--   ns.ApplyAnchorStrategy            where the bar sits
--   ns.ShouldUseNativeVisualOnly      whether Blizzard draws it instead of us
--   ns.ApplyAppearanceToBar           / ToNativeBar
--   ns.ApplyAppearanceToOverlay       / ToNativeOverlay
--   ns.ApplyAppearanceToOverAbsorbGlow
--
-- Change how a bar is painted and the preview changes with it, because it *is* the painting
-- code. The only thing standing in is the frame identity: these are our own StatusBars
-- rather than Blizzard's compact unit frame.
--
-- Deliberately not registered in ns.absorbCache / ns.overlayCache. Those caches mean "frames
-- we have taken over from Blizzard and must hand back", which the preview is not — and
-- CleanupStaleCacheEntries walks them looking for a displayedUnit, so a preview parked in
-- there would be released out from under the panel every five seconds.

local PREVIEW_MAX_HEALTH = 100

--- How far past maximum health the overshielded preview reaches, as a fraction of maximum.
local OVERSHIELD_OVERFLOW = 0.25

--- Absorb amount for a given situation.
--
-- The shielded case is `maxHealth - health` by definition rather than by choice: "shielded"
-- means health plus absorb has not exceeded maximum, so the largest shield that can exist
-- without overshielding is exactly the missing health. At full health there is no such
-- shield, and the preview showing nothing is the truth about this addon, not a gap in it.
local function ResolveAbsorb(shieldState, health, maxHealth)
	if shieldState == "overshielded" then
		return (maxHealth - health) + maxHealth * OVERSHIELD_OVERFLOW
	end

	if shieldState == "shielded" then
		return maxHealth - health
	end

	return 0
end

local Surface = {}
Surface.__index = Surface

--- Builds the replica. Nothing is created until this is called, so the options panel pays
-- for it on first open and a user who never opens options pays nothing.
-- @param parent Frame to parent the replica to
-- @return surface object; `surface.container` is the frame to position
function ns.BuildPreviewSurface(parent)
	local container = ns.CreateFrame("Frame", nil, parent)

	local healthBar = ns.CreateFrame("StatusBar", nil, container)
	healthBar:SetAllPoints(container)
	healthBar:SetMinMaxValues(0, PREVIEW_MAX_HEALTH)
	healthBar:SetValue(PREVIEW_MAX_HEALTH)

	-- Frame levels mirror GetOrCreateBar: absorb at the health bar's level, overlay one above.
	local absorb = ns.CreateFrame("StatusBar", nil, healthBar)
	absorb:SetFrameLevel(healthBar:GetFrameLevel())
	absorb:SetMinMaxValues(0, PREVIEW_MAX_HEALTH)

	local overlay = ns.CreateFrame("StatusBar", nil, healthBar)
	overlay:SetFrameLevel(healthBar:GetFrameLevel() + 1)
	overlay:SetMinMaxValues(0, PREVIEW_MAX_HEALTH)

	local glow = container:CreateTexture(nil, "OVERLAY")
	glow:Hide()

	local surface = setmetatable({
		container = container,
		healthBar = healthBar,
		absorb = absorb,
		overlay = overlay,
		glow = glow,
		shieldState = "shielded",
		healthFraction = 0.6,
	}, Surface)

	return surface
end

--- Which situation to show: "unshielded", "shielded" or "overshielded".
-- Session state; never saved.
function Surface:SetShieldState(shieldState)
	self.shieldState = shieldState
end

--- How full the health bar is, 0 to 1. Session state; never saved.
function Surface:SetHealthFraction(fraction)
	if fraction < 0 then
		fraction = 0
	elseif fraction > 1 then
		fraction = 1
	end
	self.healthFraction = fraction
end

--- Repaints from a profile.
-- @param profile Profile table; defaults to the active one, so the panel can pass a
--                pending profile later without this needing to know about it
function Surface:Render(profile)
	profile = profile or ns.Settings.Profile()
	if not profile then
		return
	end

	local maxHealth = PREVIEW_MAX_HEALTH
	local health = maxHealth * self.healthFraction
	local absorbValue = ResolveAbsorb(self.shieldState, health, maxHealth)
	local glowVisible = self.shieldState == "overshielded"

	self.healthBar:SetValue(health)

	-- The glow is painted through the same guard the pipeline uses: the appearance function
	-- returns early on a hidden glow, so visibility has to be set first.
	self.glow:SetShown(glowVisible)
	if glowVisible then
		ns.ApplyAppearanceToOverAbsorbGlow(self.glow, profile)
	end

	local healthTexture = self.healthBar:GetStatusBarTexture()
	local anchorMode = ns.NormalizeAnchorMode(
		ns.ResolveAnchorMode(profile, self.shieldState), healthTexture)

	-- The same decision the pipeline makes. In this mode the addon stops drawing and lets
	-- Blizzard's own absorb bars show through, painted with the user's colours -- so the
	-- preview paints through the native entry points rather than the custom ones.
	local useNativeVisualOnly = ns.ShouldUseNativeVisualOnly(profile, self.shieldState)

	for _, bar in ns.ipairs({ self.absorb, self.overlay }) do
		bar:ClearAllPoints()
		ns.ApplyAnchorStrategy(bar, self.container, self.healthBar, anchorMode, healthTexture)
		bar:SetMinMaxValues(0, maxHealth)
		bar:SetValue(absorbValue)
		bar:Show()
	end

	if useNativeVisualOnly then
		ns.ApplyAppearanceToNativeBar(self.absorb, glowVisible, profile)
		ns.ApplyAppearanceToNativeOverlay(self.overlay, glowVisible, profile)
		return
	end

	ns.ApplyAppearanceToBar(self.absorb, glowVisible, profile)
	ns.ApplyAppearanceToOverlay(self.overlay, glowVisible, profile)
end
