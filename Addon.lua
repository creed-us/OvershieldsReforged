local ADDON_NAME, ns = ...

--- The addon object, and when its lifecycle methods run.
--
-- Replaces AceAddon-3.0, AceConsole-3.0 and AceEvent-3.0. Between them those three cost
-- 39 KB of embedded library for a two-phase init, a print helper and two slash commands —
-- and AceEvent had no call sites at all, because every event frame in this addon is a raw
-- CreateFrame and always was.
--
-- The contract other files rely on is unchanged: a global `OvershieldsReforged` carrying
-- `OnInitialize`, `OnEnable`, `Print` and `RegisterChatCommand`, with `OnInitialize` running
-- once the saved variables are available and `OnEnable` at login. Core.lua supplies the two
-- lifecycle methods; this file only decides when to call them.

local addon = {
	name = ADDON_NAME,
}

OvershieldsReforged = addon

-------------------------------------------------------------------------------
-- Output
-------------------------------------------------------------------------------

-- Matches what AceConsole produced, down to the colour code, so the chat output users
-- already recognise doesn't change: "|cff33ff99Overshields_Reforged|r: <args, space-joined>".
local PRINT_PREFIX = "|cff33ff99" .. ADDON_NAME .. "|r:"

-- Reused rather than allocated per call, the way AceConsole did it. Bounded concat means
-- entries left over from a longer previous call are never read.
local printBuffer = {}

function addon:Print(...)
	local count = select("#", ...)

	printBuffer[1] = PRINT_PREFIX
	for index = 1, count do
		printBuffer[index + 1] = tostring(select(index, ...))
	end

	DEFAULT_CHAT_FRAME:AddMessage(table.concat(printBuffer, " ", 1, count + 1))
end

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------

-- AceConsole keyed its SlashCmdList entries "ACECONSOLE_<COMMAND>", which is shared across
-- every addon using the library and collides when two of them register the same command.
-- Keying by our own name instead is strictly safer and costs nothing.
local SLASH_KEY_PREFIX = "OVERSHIELDS_REFORGED_"

--- Registers a slash command.
-- @param command Command word without the leading slash, e.g. "osr"
-- @param handler Function, or the name of a method on the addon object
function addon:RegisterChatCommand(command, handler)
	local key = SLASH_KEY_PREFIX .. command:upper()

	_G["SLASH_" .. key .. "1"] = "/" .. command:lower()

	SlashCmdList[key] = function(input, editBox)
		local callback = handler
		if type(callback) == "string" then
			-- Resolved at call time, not registration time, so a handler defined in a file
			-- loaded after this one still works.
			callback = addon[callback]
		end
		callback(addon, input, editBox)
	end
end

-------------------------------------------------------------------------------
-- Lifecycle
-------------------------------------------------------------------------------

local initialized = false

local function Initialize()
	if initialized then
		return
	end
	initialized = true

	if addon.OnInitialize then
		addon:OnInitialize()
	end
end

local lifecycleFrame = ns.CreateFrame("Frame")
lifecycleFrame:RegisterEvent("ADDON_LOADED")
lifecycleFrame:RegisterEvent("PLAYER_LOGIN")
lifecycleFrame:SetScript("OnEvent", function(self, event, loadedAddon)
	if event == "ADDON_LOADED" then
		if loadedAddon ~= ADDON_NAME then
			return
		end

		self:UnregisterEvent("ADDON_LOADED")
		Initialize()
		return
	end

	self:UnregisterEvent("PLAYER_LOGIN")

	-- ADDON_LOADED always precedes PLAYER_LOGIN, so this is belt and braces — but OnEnable
	-- reads self.db, which OnInitialize creates, and the failure would be a nil index deep
	-- in the hook rather than anything that points back here.
	Initialize()

	if addon.OnEnable then
		addon:OnEnable()
	end
end)
