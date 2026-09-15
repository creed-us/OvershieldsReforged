--- Tests for the preview surface.
--
-- The claim this file has to defend is "preview parity by construction": the replica is
-- painted by the pipeline's own functions, so it cannot drift from what the user actually
-- sees. Two things follow, and both are tested here rather than assumed.
--
-- One, every anchor mode and shield state has to survive the round trip -- including
-- health_right while shielded, where the addon stops drawing and hands the visuals back to
-- Blizzard. A preview that silently skipped that case would misrepresent the single setting
-- users find hardest to reason about.
--
-- Two, the replica must stay out of ns.absorbCache and ns.overlayCache. Those mean "frames
-- we took over from Blizzard and owe back"; CleanupStaleCacheEntries walks them looking for
-- a displayedUnit and releases anything that hasn't got one, which would tear the preview
-- down every five seconds.

local lu = require("luaunit")
local load_addon = require("load_addon")
local mock_frame = require("mock_frame")

local FILES = {
	"Constants.lua",
	"Settings.lua",
	"Instrumentation.lua",
	"Utilities.lua",
	"BarLifecycle.lua",
	"FrameRegistry.lua",
	"ShieldState.lua",
	"AnchorStrategy.lua",
	"ProfileDefaults.lua",
	"ProfileMigration.lua",
	"AppearanceManager.lua",
	"Preview.lua",
}

local ABSORB_COLOR = { r = 0.1, g = 0.2, b = 0.3, a = 0.4 }
local OVERABSORB_COLOR = { r = 0.9, g = 0.8, b = 0.7, a = 0.6 }

local function NewProfile(overrides)
	local profile = {
		absorbColor = ABSORB_COLOR,
		absorbTexture = "Interface\\RaidFrame\\Shield-Fill",
		absorbBlendMode = "ADD",
		overlayColor = { r = 1, g = 1, b = 1, a = 0.5 },
		overlayTexture = "Interface\\RaidFrame\\Shield-Overlay",
		overlayBlendMode = "BLEND",
		overAbsorbColor = OVERABSORB_COLOR,
		overAbsorbTexture = "Interface\\RaidFrame\\Shield-Fill",
		overAbsorbBlendMode = "ADD",
		overAbsorbOverlayColor = { r = 1, g = 1, b = 1, a = 0.5 },
		overAbsorbOverlayTexture = "Interface\\RaidFrame\\Shield-Overlay",
		overAbsorbOverlayBlendMode = "BLEND",
		overAbsorbGlowColor = { r = 0.5, g = 0.5, b = 0.5, a = 1 },
		overAbsorbGlowTexture = "Interface\\RaidFrame\\Shield-Overshield",
		overAbsorbGlowBlendMode = "ADD",
		anchorModeShielded = "frame_right",
		anchorModeOvershielded = "frame_right",
	}
	for key, value in pairs(overrides or {}) do
		profile[key] = value
	end
	return profile
end

local function NewSurface(overrides)
	local ns, stub = load_addon.NewNamespace(FILES)
	ns.StyleCache = {}
	local profile = NewProfile(overrides)
	ns.Settings.Bind(profile)

	local parent = mock_frame.NewFrame({ name = "Parent" })
	return ns.BuildPreviewSurface(parent), ns, profile, stub
end

-------------------------------------------------------------------------------

TestConstruction = {}

function TestConstruction:testBuildsAReplicaUnderTheGivenParent()
	local surface = NewSurface()

	lu.assertNotNil(surface.container)
	lu.assertNotNil(surface.healthBar)
	lu.assertNotNil(surface.absorb)
	lu.assertNotNil(surface.overlay)
	lu.assertNotNil(surface.glow)
end

function TestConstruction:testStaysOutOfTheFrameRegistry()
	local surface, ns = NewSurface()
	surface:Render()

	lu.assertNil(ns.next(ns.absorbCache),
		"the preview is not a frame we owe back to Blizzard; CleanupStaleCacheEntries "
		.. "would release it every five seconds")
	lu.assertNil(ns.next(ns.overlayCache))
end

function TestConstruction:testLayersTheOverlayAboveTheAbsorbBar()
	local surface = NewSurface()

	lu.assertTrue(surface.overlay:GetFrameLevel() > surface.absorb:GetFrameLevel(),
		"same ordering GetOrCreateBar gives the live frames")
end

-------------------------------------------------------------------------------

TestShieldStates = {}

function TestShieldStates:testUnshieldedShowsNoAbsorb()
	local surface = NewSurface()
	surface:SetShieldState("unshielded")
	surface:SetHealthFraction(0.6)

	surface:Render()

	lu.assertEquals(surface.absorb:GetValue(), 0)
	lu.assertFalse(surface.glow:IsVisible())
end

function TestShieldStates:testShieldedFillsExactlyTheMissingHealth()
	-- Not an arbitrary choice: "shielded" means health plus absorb has not exceeded maximum,
	-- so the largest shield that can exist without overshielding is the missing health.
	local surface = NewSurface()
	surface:SetShieldState("shielded")
	surface:SetHealthFraction(0.6)

	surface:Render()

	local _, maxHealth = surface.absorb:GetMinMaxValues()
	lu.assertAlmostEquals(surface.healthBar:GetValue() + surface.absorb:GetValue(), maxHealth, 0.001)
	lu.assertFalse(surface.glow:IsVisible())
end

function TestShieldStates:testShieldedAtFullHealthShowsNothing()
	-- There is no such thing as a non-overshielding shield at full health. Showing nothing
	-- is the truth about this addon rather than a gap in the preview.
	local surface = NewSurface()
	surface:SetShieldState("shielded")
	surface:SetHealthFraction(1)

	surface:Render()

	lu.assertEquals(surface.absorb:GetValue(), 0)
end

function TestShieldStates:testOvershieldedExceedsMaximumHealth()
	local surface = NewSurface()
	surface:SetShieldState("overshielded")
	surface:SetHealthFraction(0.6)

	surface:Render()

	local _, maxHealth = surface.absorb:GetMinMaxValues()
	lu.assertTrue(surface.healthBar:GetValue() + surface.absorb:GetValue() > maxHealth)
	lu.assertTrue(surface.glow:IsVisible())
end

function TestShieldStates:testOvershieldedOverflowsAtAnyHealth()
	for _, fraction in ipairs({ 0, 0.25, 0.5, 0.75, 1 }) do
		local surface = NewSurface()
		surface:SetShieldState("overshielded")
		surface:SetHealthFraction(fraction)

		surface:Render()

		local _, maxHealth = surface.absorb:GetMinMaxValues()
		lu.assertTrue(surface.healthBar:GetValue() + surface.absorb:GetValue() > maxHealth,
			"overshielded must overflow at health fraction " .. fraction)
	end
end

function TestShieldStates:testHealthFractionIsClamped()
	local surface = NewSurface()

	surface:SetHealthFraction(5)
	surface:Render()
	local _, maxHealth = surface.healthBar:GetMinMaxValues()
	lu.assertEquals(surface.healthBar:GetValue(), maxHealth)

	surface:SetHealthFraction(-2)
	surface:Render()
	lu.assertEquals(surface.healthBar:GetValue(), 0)
end

-------------------------------------------------------------------------------

TestAnchorModes = {}

--- Every mode the options dropdowns offer, against both states that use them.
local ANCHOR_MODES = { "health_left", "health_right", "frame_left", "frame_right" }

function TestAnchorModes:testEveryModeRepositionsTheBars()
	for _, mode in ipairs(ANCHOR_MODES) do
		for _, state in ipairs({ "shielded", "overshielded" }) do
			local key = state == "shielded" and "anchorModeShielded" or "anchorModeOvershielded"
			local surface = NewSurface({ [key] = mode })
			surface:SetShieldState(state)
			surface:SetHealthFraction(0.5)

			surface:Render()

			lu.assertNotNil(mock_frame.LastCall(surface.absorb, "SetReverseFill"),
				mode .. " / " .. state .. ": the anchor strategy never ran")
			lu.assertNotNil(mock_frame.LastCall(surface.absorb, "ClearAllPoints"),
				mode .. " / " .. state .. ": points were not reset before re-anchoring")
		end
	end
end

function TestAnchorModes:testUsesTheStateSpecificSetting()
	-- The two dropdowns are independent; rendering the overshielded state must not read the
	-- shielded one.
	local surface = NewSurface({
		anchorModeShielded = "health_left",
		anchorModeOvershielded = "frame_right",
	})
	surface:SetShieldState("overshielded")
	surface:SetHealthFraction(0.5)

	surface:Render()

	-- frame_right reverses the fill; health_left would too, but anchors to the health
	-- texture instead. SetPoint calls distinguish them.
	local points = mock_frame.CallsTo(surface.absorb, "SetPoint")
	lu.assertEquals(#points, 4, "frame_right anchors all four sides")
end

function TestAnchorModes:testHealthRightWhileShieldedPaintsThroughTheNativePath()
	-- The one mode where the addon stops drawing and lets Blizzard's bars show through.
	-- The preview has to follow the same branch, or it misrepresents the default setting.
	local surface, ns, profile = NewSurface({ anchorModeShielded = "health_right" })
	surface:SetShieldState("shielded")
	surface:SetHealthFraction(0.5)

	lu.assertTrue(ns.ShouldUseNativeVisualOnly(profile, "shielded"),
		"precondition: this is the native-visual-only case")

	surface:Render()
	surface:Render()

	-- Both paths paint the same colour, so colour alone proves nothing. What separates them
	-- is that the native entry points clear the style cache first and re-apply every time --
	-- Blizzard can reset its own bars whenever it likes. The custom path trusts the cache and
	-- skips an unchanged repaint, so a second render calling SetStatusBarColor again is the
	-- evidence that the native branch ran.
	local repaints = mock_frame.CallsTo(surface.absorb, "SetStatusBarColor")
	lu.assertEquals(#repaints, 2,
		"native-visual-only must re-apply on every render, not trust the style cache")
	lu.assertEquals(repaints[1].args[1], ABSORB_COLOR.r)
end

function TestAnchorModes:testTheCustomPathTrustsTheStyleCache()
	-- The other half of the discriminator above: with any other anchor mode the addon draws
	-- its own bars, and an unchanged repaint is skipped.
	local surface = NewSurface({ anchorModeShielded = "frame_right" })
	surface:SetShieldState("shielded")
	surface:SetHealthFraction(0.5)

	surface:Render()
	surface:Render()

	lu.assertEquals(#mock_frame.CallsTo(surface.absorb, "SetStatusBarColor"), 1)
end

-------------------------------------------------------------------------------

TestPainting = {}

function TestPainting:testPaintsFromTheProfileItIsGiven()
	local surface = NewSurface()
	surface:SetShieldState("shielded")
	surface:SetHealthFraction(0.5)

	surface:Render()

	local color = mock_frame.LastCall(surface.absorb, "SetStatusBarColor")
	lu.assertNotNil(color)
	lu.assertEquals({ color.args[1], color.args[2], color.args[3], color.args[4] },
		{ ABSORB_COLOR.r, ABSORB_COLOR.g, ABSORB_COLOR.b, ABSORB_COLOR.a })
end

function TestPainting:testUsesTheOverAbsorbColoursWhenOvershielded()
	local surface = NewSurface()
	surface:SetShieldState("overshielded")
	surface:SetHealthFraction(0.5)

	surface:Render()

	local color = mock_frame.LastCall(surface.absorb, "SetStatusBarColor")
	lu.assertEquals(color.args[1], OVERABSORB_COLOR.r,
		"overshielded reads the overAbsorb group, not the shield group")
end

function TestPainting:testAcceptsAnExplicitProfile()
	-- The panel will want to paint a profile that isn't the bound one -- a pending edit, or
	-- a profile being previewed before it is switched to.
	local surface = NewSurface()
	surface:SetShieldState("shielded")
	surface:SetHealthFraction(0.5)

	local other = NewProfile({ absorbColor = { r = 0, g = 1, b = 0, a = 1 } })
	surface:Render(other)

	local color = mock_frame.LastCall(surface.absorb, "SetStatusBarColor")
	lu.assertEquals({ color.args[1], color.args[2] }, { 0, 1 })
end

function TestPainting:testPaintsTheGlowOnlyWhenItIsShowing()
	-- ApplyAppearanceToOverAbsorbGlow returns early on a hidden glow, so visibility has to
	-- be set before it is called, not after.
	local surface = NewSurface()
	surface:SetShieldState("shielded")
	surface:Render()
	lu.assertNil(mock_frame.LastCall(surface.glow, "SetVertexColor"))

	surface:SetShieldState("overshielded")
	surface:Render()
	lu.assertNotNil(mock_frame.LastCall(surface.glow, "SetVertexColor"))
end

function TestPainting:testDoesNothingBeforeTheDatabaseIsReady()
	local surface, ns = NewSurface()
	ns.Settings.Bind(nil)

	surface:Render()

	lu.assertNil(mock_frame.LastCall(surface.absorb, "SetStatusBarColor"))
end
