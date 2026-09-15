local ADDON_NAME, ns = ...

--- Closes the load-time bracket opened in LoadProbe.lua, and records one sample per
-- session so builds can be compared instead of guessed at.
--
-- Must be the *last* TOC entry, below the alpha-gated Debug.lua, so the span covers every
-- file the client loads for this addon in every build flavour.
--
-- Samples land in their own saved variable rather than in the AceDB store, on purpose:
-- `/osr reset` wipes OvershieldsReforgedDB, profile switches move it around, and the data
-- layer itself is scheduled to change underneath this measurement. A separate table
-- survives all three.

ns.loadMs = ns.loadStartedAt and (debugprofilestop() - ns.loadStartedAt) or nil

--- How many samples to keep. Fifty is ~5 measurement runs of ten reloads.
ns.BENCH_HISTORY_LIMIT = 50

--- Seconds to wait after entering the world before sampling memory. Long enough for the
-- initial appearance pass and the first batch cycles to have run, short enough that the
-- user hasn't opened anything yet.
local MEMORY_SAMPLE_DELAY = 10

-------------------------------------------------------------------------------
-- Store operations (pure — no client APIs, so the suite can exercise them)
-------------------------------------------------------------------------------

--- Appends a record, trimming the oldest entries so the store never exceeds `limit`.
-- @param store Array of records, modified in place
-- @param record The record to append
-- @param limit Maximum entries to keep; omitted or non-positive means unbounded
-- @return the store
function ns.AppendBenchRecord(store, record, limit)
	store[#store + 1] = record

	if limit and limit > 0 then
		while #store > limit do
			table.remove(store, 1)
		end
	end

	return store
end

--- Median of one numeric field across the most recent `count` records.
-- Records missing the field, or holding a non-number, are skipped rather than counted as
-- zero — a run where the memory API was unavailable must not drag the median down.
-- @param store Array of records
-- @param field Field name, e.g. "loadMs"
-- @param count How many of the most recent records to consider; omitted means all
-- @return median (number) and the number of samples it was taken from
function ns.BenchMedian(store, field, count)
	if not store then
		return nil, 0
	end

	local first = 1
	if count and count > 0 and #store > count then
		first = #store - count + 1
	end

	local values = {}
	for index = first, #store do
		local value = store[index] and store[index][field]
		if type(value) == "number" then
			values[#values + 1] = value
		end
	end

	local total = #values
	if total == 0 then
		return nil, 0
	end

	table.sort(values)

	local middle = math.floor(total / 2)
	if total % 2 == 1 then
		return values[middle + 1], total
	end
	return (values[middle] + values[middle + 1]) / 2, total
end

--- Medians of every measured field, for eyeballing a run without exporting anything.
-- @param store Array of records
-- @param count How many of the most recent records to consider; omitted means all
function ns.SummarizeBench(store, count)
	local samples = store and #store or 0
	local loadMs, loadSamples = ns.BenchMedian(store, "loadMs", count)

	return {
		samples = samples,
		measured = loadSamples,
		loadMs = loadMs,
		memKB = ns.BenchMedian(store, "memKB", count),
		luaKB = ns.BenchMedian(store, "luaKB", count),
		latest = samples > 0 and store[samples] or nil,
	}
end

-------------------------------------------------------------------------------
-- Client sampling
-------------------------------------------------------------------------------

-- Resolved once at load. The memory functions were left in the global namespace when most
-- of the addon API moved under C_AddOns, but not uniformly across builds, so both spellings
-- are checked rather than assumed. A nil here degrades to a record without a memory field,
-- which BenchMedian already skips.
local UpdateMemory = UpdateAddOnMemoryUsage or (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage)
local GetMemory = GetAddOnMemoryUsage or (C_AddOns and C_AddOns.GetAddOnMemoryUsage)
local GetNumAddOns = (C_AddOns and C_AddOns.GetNumAddOns) or _G.GetNumAddOns
local GetAddOnInfo = (C_AddOns and C_AddOns.GetAddOnInfo) or _G.GetAddOnInfo
local GetAddOnMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata

local addOnIndex = nil

local function ResolveAddOnIndex()
	if addOnIndex or not GetNumAddOns or not GetAddOnInfo then
		return addOnIndex
	end

	for index = 1, GetNumAddOns() do
		if GetAddOnInfo(index) == ADDON_NAME then
			addOnIndex = index
			return addOnIndex
		end
	end

	return nil
end

--- This addon's memory footprint in KB, or nil when the client won't say.
--
-- Worth knowing when reading the result: LibStub bills a shared library to whichever addon
-- loaded it first, so on an account running any other Ace3 addon most of Libs/ is charged
-- elsewhere and this number understates what the removal actually frees. Take the headline
-- figure from a profile with only this addon enabled.
local function SampleMemoryKB()
	local index = ResolveAddOnIndex()
	if not index or not UpdateMemory or not GetMemory then
		return nil
	end

	UpdateMemory()
	return GetMemory(index)
end

local function RecordSample()
	OvershieldsReforgedBench = OvershieldsReforgedBench or {}

	local clientVersion, clientBuild, _, tocVersion = GetBuildInfo()

	ns.AppendBenchRecord(OvershieldsReforgedBench, {
		loadMs = ns.loadMs,
		memKB = SampleMemoryKB(),
		luaKB = collectgarbage and collectgarbage("count") or nil,
		version = GetAddOnMetadata and GetAddOnMetadata(ADDON_NAME, "Version") or nil,
		client = clientVersion,
		build = clientBuild,
		toc = tocVersion,
		at = time(),
	}, ns.BENCH_HISTORY_LIMIT)
end

-- One sample per session. PLAYER_ENTERING_WORLD also fires on every zone and instance
-- change, so the registration is dropped after the first.
local probeFrame = ns.CreateFrame("Frame")
probeFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
probeFrame:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_ENTERING_WORLD")
	C_Timer.After(MEMORY_SAMPLE_DELAY, RecordSample)
end)

-------------------------------------------------------------------------------
-- Readback
-------------------------------------------------------------------------------

-- `ns` is file-local and unreachable from chat, so the numbers are mirrored onto the
-- global addon object. No slash command needed:
--
--     /dump OvershieldsReforged.loadMs      this session's load time in ms
--     /dump OvershieldsReforged:Bench()     medians across the stored samples
--     /dump OvershieldsReforgedBench        the raw records
--
-- Unlike the probes, these readers are not frozen — changing how the data is *displayed*
-- doesn't invalidate a series, only changing how it's measured does.
if OvershieldsReforged then
	OvershieldsReforged.loadMs = ns.loadMs

	--- Medians across the stored samples.
	-- @param count How many of the most recent samples to include; omitted means all
	function OvershieldsReforged:Bench(count)
		return ns.SummarizeBench(OvershieldsReforgedBench, count)
	end
end
