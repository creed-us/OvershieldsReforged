local _, ns = ...

--- Carries settings over from before the addon's folder was renamed.
--
-- The game names the settings file after the folder, and only reads it if that folder is
-- installed. Releases therefore include an empty addon with the old name (OldSettings in the
-- repository), which is loaded once, when there are no settings under the new name yet.

local OLD_FOLDER = "Overshields_Reforged"

local message

--- Loads the old settings, if there are any. Has to run before the database is created.
function ns.ImportOldSettings()
	if OvershieldsReforgedDB or not C_AddOns.DoesAddOnExist(OLD_FOLDER) then
		return
	end

	-- A real old version may still be in the folder. Loading it would run the addon twice.
	if not C_AddOns.IsAddOnLoadOnDemand(OLD_FOLDER) then
		return
	end

	-- The game remembers it if the player had disabled the old version.
	C_AddOns.EnableAddOn(OLD_FOLDER)

	local loaded, reason = C_AddOns.LoadAddOn(OLD_FOLDER)
	if OvershieldsReforgedDB then
		message = "Your settings were carried over. You can delete the " .. OLD_FOLDER .. " folder."
	elseif not loaded then
		reason = tostring(reason)
		message = ADDON_LOAD_FAILED:format(OLD_FOLDER, _G["ADDON_" .. reason] or reason)
	end
end

--- Tells the player at login what happened to the old settings, if there is something to tell.
function ns.ReportSettingsImport()
	if message then
		OvershieldsReforged:Print(message)
		message = nil
	end
end
