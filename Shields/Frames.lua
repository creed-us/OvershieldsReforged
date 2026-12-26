local _, ns = ...

--- Shows the addon's shields on Blizzard's raid, group and pet frames.
--
-- Blizzard updates its shields in CompactUnitFrame_UpdateHealPrediction, at most once per frame and screen update.
-- This file draws the addon's shield right after that. Blizzard's own shield is made transparent and nothing else, so the
-- frame still tells whether the unit has a shield, and has its original look when the addon lets go of it.

local Frames = {}
ns.Frames = Frames

local kinds = setmetatable({}, { __mode = "k" }) -- [frame] = "group", "raid", or false for any other frame
local bars = setmetatable({}, { __mode = "k" }) -- [frame] = its ShieldBar
local isManaged = setmetatable({}, { __mode = "k" }) -- [frame] = true while Blizzard's shield is transparent

--- The game uses the same kind of frame for nameplates and arena opponents, which the addon leaves alone.
local function KindOf(frame)
	if frame:IsForbidden() or not frame.totalAbsorb or not frame.overAbsorbGlow then
		return false
	end
	local parent = frame:GetParent()
	for _ = 1, 2 do -- raid frames can be inside a frame for their group
		if not parent or parent:IsForbidden() then
			return false
		elseif parent == CompactPartyFrame then
			return "group"
		elseif parent == CompactRaidFrameContainer then
			return "raid"
		end
		parent = parent:GetParent()
	end
	return false
end

local function IsEnabled(frame, profile)
	local unit = frame.unit -- `displayedUnit` is a pet while the player is in a vehicle
	if not unit then
		return false
	elseif unit:find("pet", 1, true) then
		return profile.enablePets
	elseif kinds[frame] == "raid" then
		return profile.enableRaid
	end
	return profile.enableParty
end

local function SetBlizzardAlpha(frame, alpha)
	frame.totalAbsorb:SetAlpha(alpha)
	frame.overAbsorbGlow:SetAlpha(alpha)
	if frame.totalAbsorbOverlay then
		frame.totalAbsorbOverlay:SetAlpha(alpha)
	end
	if frame.TotalAbsorbLeftShadow then
		frame.TotalAbsorbLeftShadow:SetAlpha(alpha)
	end
end

local function Update(frame)
	local profile, bar = ns.Settings.profile, bars[frame]
	if not IsEnabled(frame, profile) then
		if isManaged[frame] then
			isManaged[frame] = nil
			SetBlizzardAlpha(frame, 1)
			bar:Hide()
		end
		return
	end

	local state = frame.overAbsorbGlow:IsShown() and "overshield" or frame.totalAbsorb:IsShown() and "shield"
	if state then
		if not bar then
			bar = ns.ShieldBar.New(frame)
			bars[frame] = bar
		end
		if not isManaged[frame] then
			isManaged[frame] = true
			SetBlizzardAlpha(frame, 0)
		end
		bar:Draw(state, profile, UnitGetTotalAbsorbs(frame.displayedUnit))
	elseif bar then
		bar:Hide()
	end
end

--- Applies changed settings to all frames.
function Frames.Refresh()
	for _, bar in pairs(bars) do
		bar:Invalidate()
	end
	for frame, kind in pairs(kinds) do
		if kind and frame:IsShown() then
			Update(frame)
		end
	end
end

function Frames.Start()
	hooksecurefunc("CompactUnitFrame_UpdateHealPrediction", function(frame)
		local kind = kinds[frame]
		if kind == nil then
			kind = KindOf(frame)
			kinds[frame] = kind
		end
		if kind then
			Update(frame)
		end
	end)
	ns.Settings.OnChange(Frames.Refresh)
end
