local _, ns = ...

--- What players can choose from for the look of shields.

local Textures = {}
ns.Textures = Textures

local L = ns.L

--- Where a shield is drawn: { [saved value] = name }.
Textures.POSITIONS = {
	health_right = L.POSITION_AFTER_HEALTH,
	health_left = L.POSITION_OVER_HEALTH,
	frame_left = L.POSITION_LEFT,
	frame_right = L.POSITION_RIGHT,
}
Textures.POSITION_ORDER = { "health_right", "health_left", "frame_left", "frame_right" }

--- How a texture is mixed with what is behind it.
Textures.BLENDS = {
	BLEND = L.BLEND_NORMAL,
	ADD = L.BLEND_BRIGHTEN,
	MOD = L.BLEND_DARKEN,
	ALPHAKEY = L.BLEND_HARD_EDGES,
	DISABLE = L.BLEND_SOLID,
}
Textures.BLEND_ORDER = { "BLEND", "ADD", "MOD", "ALPHAKEY", "DISABLE" }

-- Each choice is { texture, name }. A texture is a file or the name of an atlas, which is a part of a larger file.

local BARS = {
	{ "Interface\\RaidFrame\\Shield-Fill", "Default" },
	{ "Interface\\TargetingFrame\\UI-StatusBar", "Smooth" },
	{ "Interface\\Buttons\\WHITE8X8", "Flat" },
}

local PATTERNS = {
	{ "Interface\\RaidFrame\\Shield-Overlay", "Default" },
	{ ns.NONE, L.NONE },
}

local GLOWS = {
	{ "Interface\\RaidFrame\\Shield-Overshield", "Default" },
	{ ns.NONE, L.NONE },
	{ "Interface\\CastingBar\\UI-CastingBar-Spark", "Cast Bar" },
	{ "Interface\\Cooldown\\star4", "Star" },
	{ "Interface\\Cooldown\\starburst", "Starburst" },
	{ "stormcapture-spark-air", "Air" },
	{ "Mage-ArcaneCharge-Spark", "Arcane Charge" },
	{ "Mage-ArcaneCharge-SmallSpark", "Arcane Charge, Small" },
	{ "BastionAnima-Horizontal-Spark", "Bastion" },
	{ "worldstate-capturebar-spark-bastionarmor", "Bastion Armor" },
	{ "worldstate-capturebar-spark-neutral-bastionarmor", "Bastion Armor, Neutral" },
	{ "worldstate-capturebar-spark-boss", "Capture Bar, Boss" },
	{ "worldstate-capturebar-spark-factions", "Capture Bar, Factions" },
	{ "worldstate-capturebar-spark-lfd", "Capture Bar, Dungeon" },
	{ "worldstate-capturebar-spark-target", "Capture Bar, Target" },
	{ "worldstate-capturebar-spark-white", "Capture Bar, White" },
	{ "cosmic-bar-spark", "Cosmic" },
	{ "UI-Frame-DastardlyDuos-ProgressBar-Spark", "Dastardly Duos" },
	{ "stormcapture-spark-earth", "Earth" },
	{ "worldstate-capturebar-spark-casualformal-embercourt", "Ember Court" },
	{ "cast-empowered-pipflare", "Empowered Cast" },
	{ "UI-Frame-Bar-Spark", "Frame Bar" },
	{ "honorsystem-bar-spark", "Honor" },
	{ "Insanity-Spark", "Insanity" },
	{ "islands-queue-progressbar-spark", "Island Expedition" },
	{ "CovenantSanctum-Reservoir-Spark-Kyrian", "Kyrian" },
	{ "CovenantSanctum-Reservoir-Spark-Glow-Kyrian", "Kyrian, Bright" },
	{ "Legionfall_BarSpark", "Legionfall" },
	{ "Garr_MissionFX-Glow", "Mission" },
	{ "Garr_MissionFX-Lines", "Mission Lines" },
	{ "CovenantSanctum-Reservoir-Spark-Necrolord", "Necrolord" },
	{ "CovenantSanctum-Reservoir-Spark-Glow-Necrolord", "Necrolord, Bright" },
	{ "CovenantSanctum-Reservoir-Spark-Nightfae", "Night Fae" },
	{ "CovenantSanctum-Reservoir-Spark-Glow-Nightfae", "Night Fae, Bright" },
	{ "objectivewidget-bar-spark-left", "Objective, Left" },
	{ "objectivewidget-bar-spark-neutral", "Objective, Neutral" },
	{ "objectivewidget-bar-spark-right", "Objective, Right" },
	{ "XPBarAnim-OrangeSpark", "Orange" },
	{ "plunderstorm-stormbar-spark", "Plunderstorm" },
	{ "widgetstatusbar-spark", "Status Bar" },
	{ "CovenantSanctum-Reservoir-Spark-Venthyr", "Venthyr" },
	{ "CovenantSanctum-Reservoir-Spark-Glow-Venthyr", "Venthyr, Bright" },
	{ "Warlock-Shard-Spark", "Warlock" },
	{ "stormcapture-spark-water", "Water" },
	{ "GenericWidgetBar-Spark-Line", "Widget Line" },
	{ "UI-World-Quest-spark", "World Quest" },
}

--- True if `asset` is the name of an atlas. Files have a path, or a number in place of one.
local function IsAtlas(asset)
	return type(asset) == "string" and not asset:find("[\\/]")
end

--- False for an atlas that the game no longer has.
function Textures.Exists(asset)
	return asset == ns.NONE or not IsAtlas(asset) or C_Texture.GetAtlasInfo(asset) ~= nil
end

--- Shows a file or an atlas in a texture. With `repeats`, it is repeated horizontally instead of stretched.
function Textures.Apply(texture, asset, repeats)
	local wrap = repeats and "REPEAT" or "CLAMP"
	if IsAtlas(asset) then
		texture:SetAtlas(asset, false, nil, nil, wrap, "CLAMP")
	else
		texture:SetTexture(asset, wrap, "CLAMP")
	end
	texture:SetHorizTile(repeats or false)
end

--- Returns a texture's picture and name as text for a menu.
function Textures.Label(asset, name)
	if asset == ns.NONE then
		return name
	elseif IsAtlas(asset) then
		return ("|A:%s:16:16|a %s"):format(asset, name)
	end
	return ("|T%s:16:32|t %s"):format(asset, name)
end

--- Adds the textures that other addons offer through LibSharedMedia, if it is installed.
local function AddShared(choices, mediaType, include)
	local media = LibStub and LibStub("LibSharedMedia-3.0", true)
	if not media then
		return
	end
	local listed = {}
	for _, choice in ipairs(choices) do
		listed[choice[1]] = true
	end
	for _, name in ipairs(media:List(mediaType) or {}) do
		local asset = media:Fetch(mediaType, name, true)
		if asset and not listed[asset] and (not include or include(name:lower())) then
			listed[asset] = true
			choices[#choices + 1] = { asset, name }
		end
	end
end

local function Available(choices)
	local available = {}
	for _, choice in ipairs(choices) do
		if Textures.Exists(choice[1]) then
			available[#available + 1] = choice
		end
	end
	return available
end

function Textures.Bars()
	local choices = Available(BARS)
	AddShared(choices, "statusbar")
	return choices
end

function Textures.Patterns()
	local choices = Available(PATTERNS)
	AddShared(choices, "statusbar")
	return choices
end

function Textures.Glows()
	local choices = Available(GLOWS)
	local function IsGlow(name)
		return name:find("spark") or name:find("pip")
	end
	for _, mediaType in ipairs({ "statusbar", "spark", "pip" }) do
		AddShared(choices, mediaType, IsGlow)
	end
	return choices
end
