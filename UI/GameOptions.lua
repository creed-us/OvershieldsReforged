local _, ns = ...

--- The addon's page in the game's own options.

local GameOptions = {}
ns.GameOptions = GameOptions

local L = ns.L

function GameOptions.Register()
	local page = CreateFrame("Frame")
	page:Hide()
	local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(L.TITLE)
	local text = page:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
	text:SetText(L.OPEN_WINDOW_TEXT)
	local button = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
	button:SetSize(140, 24)
	button:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -14)
	button:SetText(L.OPEN_WINDOW)
	button:SetScript("OnClick", ns.Window.Open)

	Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(page, L.TITLE))
end
