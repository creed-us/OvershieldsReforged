local ADDON_NAME, ns = ...

--- Starts the addon and handles its slash commands.

local L = ns.L

function ns.Print(message)
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99" .. L.TITLE .. "|r: " .. message)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" and name == ADDON_NAME then
		self:UnregisterEvent("ADDON_LOADED")
		self:RegisterEvent("PLAYER_LOGIN")
		ns.SettingsImport.Run()
		ns.Settings.Load()
		ns.Frames.Start()
		ns.GameOptions.Register()
	elseif event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		ns.SettingsImport.Report()
	end
end)

SLASH_OVERSHIELDSREFORGED1 = "/osr"
SLASH_OVERSHIELDSREFORGED2 = "/overshieldsreforged"
SlashCmdList.OVERSHIELDSREFORGED = function(input)
	local command = strtrim(input):lower()
	if command == "" or command == "options" or command == "o" then
		ns.Window.Toggle()
	elseif command == "reset" or command == "r" then
		ns.Menus.Confirm(L.CONFIRM_RESET_ALL, ns.Settings.ResetAll)
	else
		ns.Print(L.HELP)
	end
end
