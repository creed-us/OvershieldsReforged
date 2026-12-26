local _, ns = ...

--- Three example frames for the options window. Their shields are drawn by ShieldBar, just like those in the game.

local Preview = {}
ns.Preview = Preview

local L = ns.L

local MAX_HEALTH = 412300 -- so that the number formats differ
local NAME_HEIGHT = 18

-- `health` and `absorb` are parts of the maximum health.
local EXAMPLES = {
	{
		caption = L.PREVIEW_SHIELD,
		name = "Tidecaller",
		class = "WARRIOR",
		state = "shield",
		health = 0.6,
		absorb = 0.22,
	},
	{
		caption = L.PREVIEW_OVERSHIELD,
		name = "Emberfist",
		class = "HUNTER",
		state = "overshield",
		health = 0.7,
		absorb = 0.48,
	},
	{ caption = L.PREVIEW_FULL, name = "Rainsong", class = "WARLOCK", state = "overshield", health = 1, absorb = 0.35 },
}

local function NewExample(parent, example, width, height)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(width, height)
	local background = frame:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0.05, 0.05, 0.05)

	local healthBar = CreateFrame("StatusBar", nil, frame)
	healthBar:SetUsingParentLevel(true)
	healthBar:SetPoint("TOPLEFT", 1, -1)
	healthBar:SetPoint("BOTTOMRIGHT", -1, 1)
	healthBar:SetStatusBarTexture("Interface\\RaidFrame\\Raid-Bar-Hp-Fill")
	healthBar:GetStatusBarTexture():SetDrawLayer("BORDER")
	local color = RAID_CLASS_COLORS[example.class]
	healthBar:SetStatusBarColor(color.r, color.g, color.b)
	healthBar:SetMinMaxValues(0, MAX_HEALTH)
	healthBar:SetValue(example.health * MAX_HEALTH)
	frame.healthBar = healthBar

	-- Stands in for Blizzard's shield, which fills the missing health at most. It isn't visible itself.
	local barWidth = width - 2
	local blizzardWidth = math.min(example.absorb, 1 - example.health) * barWidth
	frame.totalAbsorb = healthBar:CreateTexture()
	frame.totalAbsorb:SetPoint("TOPLEFT", example.health * barWidth, 0)
	frame.totalAbsorb:SetPoint("BOTTOMLEFT", example.health * barWidth, 0)
	frame.totalAbsorb:SetWidth(math.max(blizzardWidth, 1))
	frame.totalAbsorb:SetShown(blizzardWidth > 0)

	local name = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	name:SetPoint("TOPLEFT", 6, -5)
	name:SetText(example.name)
	local caption = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	caption:SetPoint("TOP", frame, "BOTTOM", 0, -5)
	caption:SetText(example.caption)

	frame.shield = ns.ShieldBar.New(frame)
	return frame
end

--- Fills `box` with the example frames. Returns a function that draws them with the current settings.
function Preview.Fill(box, width, height)
	local margin = 14
	local frameWidth = (width - margin * (#EXAMPLES + 1)) / #EXAMPLES
	local frames = {}
	for index, example in ipairs(EXAMPLES) do
		local frame = NewExample(box, example, frameWidth, height - margin * 2 - NAME_HEIGHT)
		frame:SetPoint("TOPLEFT", margin + (index - 1) * (frameWidth + margin), -margin)
		frames[index] = frame
	end
	return function()
		for index, example in ipairs(EXAMPLES) do
			local shield = frames[index].shield
			shield:Invalidate()
			shield:Draw(example.state, ns.Settings.profile, example.absorb * MAX_HEALTH)
		end
	end
end
