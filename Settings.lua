local _, ns = ...

--- The one place that knows where settings live and who cares when they change.
--
-- Before this file, nine modules reached into `OvershieldsReforged.db.profile` directly and
-- `Options.lua` owned an ad-hoc refresh debounce that only its own widgets went through.
-- That made the data layer unswappable (every caller knew it was AceDB) and meant a setting
-- changed from anywhere else — a slash command, a profile switch — refreshed nothing.
--
-- Three jobs:
--   1. Hand out the active profile. `Profile()` is the hot-path read; callers still fetch
--      it once per batch and pass it down rather than calling per frame.
--   2. Read and write single settings by key, applying defaults and validation in one place
--      instead of at each call site.
--   3. Tell interested modules that something changed, coalescing the expensive reactions.
--
-- It deliberately knows nothing about AceDB: `Bind` takes a plain table. Swapping the store
-- later means changing who calls `Bind`, and nothing else.

local Settings = {}
ns.Settings = Settings

local activeProfile = nil

--- Settings whose stored value can be stale or nonsense and must be checked on read.
-- Anchor modes are the live case: a profile written by an older build can name a mode this
-- build no longer has a handler for, and the silent failure is a bar that quietly falls back
-- to default positioning. Looked up through `ns` at call time, because ProfileMigration.lua
-- loads after this file.
local VALIDATORS = {
	anchorModeShielded = function(value) return ns.IsValidAnchorMode(value) end,
	anchorModeOvershielded = function(value) return ns.IsValidAnchorMode(value) end,
}

-------------------------------------------------------------------------------
-- Binding
-------------------------------------------------------------------------------

--- Points the seam at the active profile table.
-- Called once at database setup and again whenever the active profile changes.
function Settings.Bind(profile)
	activeProfile = profile
end

--- The active profile table, or nil before the database is ready.
--
-- Pipeline code calls this once per hook fire, batch cycle or full refresh and passes the
-- result down, rather than calling it per frame — the call is cheap, but the pipeline
-- handles up to forty frames per cycle and there's no reason to pay it forty times.
function Settings.Profile()
	return activeProfile
end

-------------------------------------------------------------------------------
-- Reading and writing
-------------------------------------------------------------------------------

local function DefaultFor(key)
	local defaults = ns.ProfileDefaults and ns.ProfileDefaults.profile
	return defaults and defaults[key]
end

--- Reads one setting, falling back to the default when the stored value is missing or the
-- current build no longer considers it valid.
--
-- AceDB copies defaults into the saved table, so today the fallback rarely fires. It is here
-- because the seam has to be correct on its own terms: a store that doesn't pre-copy
-- defaults must behave identically.
function Settings.Get(key)
	local value = activeProfile and activeProfile[key]

	if value == nil then
		return DefaultFor(key)
	end

	local validator = VALIDATORS[key]
	if validator and not validator(value) then
		return DefaultFor(key)
	end

	return value
end

--- Writes one setting and announces the change.
-- Writing the value it already holds still announces: callers that re-apply a whole group
-- (the per-group Reset buttons) would otherwise have to know which keys actually moved.
function Settings.Set(key, value)
	if not activeProfile then
		return
	end

	activeProfile[key] = value
	Settings.NotifyChanged()
end

-------------------------------------------------------------------------------
-- Change notification
-------------------------------------------------------------------------------

-- Two lists, because the two reactions have genuinely different timing needs.
--
-- Immediate listeners decide whether the addon should be running at all — hibernation reads
-- the frame-scope toggles, and everything downstream checks `ns.hibernating`. Deferring that
-- would leave one refresh acting on the old answer.
--
-- Deferred listeners repaint every visible frame. Dragging a colour picker fires a write per
-- mouse movement, so these coalesce onto the last one.
local immediateListeners = {}
local deferredListeners = {}

local COALESCE_DELAY = 0.01
local pendingToken = 0

--- Registers a listener that runs on the next frame-ish, once, after a burst of changes.
function Settings.OnChanged(listener)
	deferredListeners[#deferredListeners + 1] = listener
end

--- Registers a listener that runs synchronously on every change.
-- Reserve this for things a deferred listener would then depend on.
function Settings.OnChangedNow(listener)
	immediateListeners[#immediateListeners + 1] = listener
end

--- Announces a change. Called by Set, and directly by anything that edits the profile
-- table in bulk — a profile switch, a migration — rather than key by key.
function Settings.NotifyChanged()
	for _, listener in ns.ipairs(immediateListeners) do
		listener()
	end

	pendingToken = pendingToken + 1
	local token = pendingToken

	C_Timer.After(COALESCE_DELAY, function()
		-- A later change supersedes this one; only the last token in a burst runs.
		if token ~= pendingToken then
			return
		end

		for _, listener in ns.ipairs(deferredListeners) do
			listener()
		end
	end)
end
