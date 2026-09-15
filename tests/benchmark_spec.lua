--- Tests for the load probe and the sample store.
--
-- The point of this module is to make a before/after comparison trustworthy, so the things
-- worth protecting are the ones that would silently corrupt a series: a bracket that
-- measures the wrong span, a store that grows without bound or drops the wrong end, and a
-- median that counts a failed reading as zero and drags the result down.

local lu = require("luaunit")
local load_addon = require("load_addon")

local FILES = { "LoadProbe.lua", "Constants.lua", "Benchmark.lua" }

local function NewNamespace()
	return load_addon.NewNamespace(FILES, { addon = true })
end

--- Loads the files one at a time, advancing the stub clock between the probe and the file
-- that closes the bracket. NewNamespace can't do this: it loads the whole list in one call,
-- and its Install() resets the clock on the way in.
-- @param files Repo-relative paths in TOC order
-- @param elapsedMs Milliseconds to advance after the first file
local function LoadWithElapsed(files, elapsedMs)
	local wow_stub = require("wow_stub")
	wow_stub.Install()
	wow_stub.InstallAddonStub({})

	local ns = {}
	wow_stub.profileMs = 1000
	load_addon.LoadIntoNamespace(ns, files[1])

	wow_stub.profileMs = 1000 + elapsedMs
	for index = 2, #files do
		load_addon.LoadIntoNamespace(ns, files[index])
	end

	return ns, wow_stub
end

-------------------------------------------------------------------------------

TestLoadBracket = {}

function TestLoadBracket:testMeasuresElapsedTimeAcrossTheBracket()
	local ns = LoadWithElapsed(FILES, 37.5)

	lu.assertEquals(ns.loadStartedAt, 1000, "the probe must record the clock at its own load")
	lu.assertEquals(ns.loadMs, 37.5, "the bracket reports the span between its two ends")
end

function TestLoadBracket:testMirrorsTheReadingOntoTheGlobalAddonObject()
	-- `ns` is unreachable from chat; /dump OvershieldsReforged.loadMs is the readback the
	-- measurement protocol actually uses.
	LoadWithElapsed(FILES, 42)

	lu.assertEquals(OvershieldsReforged.loadMs, 42)
end

function TestLoadBracket:testLoadMsIsNilWhenTheBracketNeverOpened()
	-- A TOC edit that drops LoadProbe.lua must produce no reading at all rather than a
	-- plausible-looking number measured from an arbitrary zero.
	local ns = LoadWithElapsed({ "Constants.lua", "Benchmark.lua" }, 37.5)

	lu.assertNil(ns.loadMs, "an unopened bracket must not report a duration")
end

-------------------------------------------------------------------------------

TestAppendBenchRecord = {}

function TestAppendBenchRecord:setUp()
	self.ns = NewNamespace()
end

function TestAppendBenchRecord:testAppendsInOrder()
	local store = {}
	self.ns.AppendBenchRecord(store, { loadMs = 1 })
	self.ns.AppendBenchRecord(store, { loadMs = 2 })

	lu.assertEquals(#store, 2)
	lu.assertEquals(store[1].loadMs, 1)
	lu.assertEquals(store[2].loadMs, 2)
end

function TestAppendBenchRecord:testDropsTheOldestOnceTheLimitIsReached()
	local store = {}
	for value = 1, 5 do
		self.ns.AppendBenchRecord(store, { loadMs = value }, 3)
	end

	lu.assertEquals(#store, 3)
	lu.assertEquals(store[1].loadMs, 3, "the oldest sample is the one that goes")
	lu.assertEquals(store[3].loadMs, 5, "the newest sample must survive")
end

function TestAppendBenchRecord:testTrimsAStoreThatIsAlreadyOverTheLimit()
	-- Lowering BENCH_HISTORY_LIMIT between builds must not leave the excess in place.
	local store = { { loadMs = 1 }, { loadMs = 2 }, { loadMs = 3 } }
	self.ns.AppendBenchRecord(store, { loadMs = 4 }, 2)

	lu.assertEquals(#store, 2)
	lu.assertEquals(store[1].loadMs, 3)
	lu.assertEquals(store[2].loadMs, 4)
end

function TestAppendBenchRecord:testKeepsEverythingWithoutALimit()
	local store = {}
	for value = 1, 4 do
		self.ns.AppendBenchRecord(store, { loadMs = value })
	end

	lu.assertEquals(#store, 4)
end

-------------------------------------------------------------------------------

TestBenchMedian = {}

function TestBenchMedian:setUp()
	self.ns = NewNamespace()
end

local function Store(values)
	local store = {}
	for _, value in ipairs(values) do
		store[#store + 1] = { loadMs = value }
	end
	return store
end

function TestBenchMedian:testOddSampleCountTakesTheMiddleValue()
	local median, samples = self.ns.BenchMedian(Store({ 30, 10, 20 }), "loadMs")

	lu.assertEquals(median, 20, "the store is unsorted; the median must sort it first")
	lu.assertEquals(samples, 3)
end

function TestBenchMedian:testEvenSampleCountAveragesTheMiddlePair()
	lu.assertEquals(self.ns.BenchMedian(Store({ 10, 20, 30, 40 }), "loadMs"), 25)
end

function TestBenchMedian:testIgnoresRecordsMissingTheField()
	-- A run where the memory API was unavailable records no memKB at all. Treating that as
	-- zero would report a spurious improvement — the exact failure this guards.
	local store = { { loadMs = 10 }, { memKB = 900 }, { loadMs = 20 }, { loadMs = 30 } }
	local median, samples = self.ns.BenchMedian(store, "loadMs")

	lu.assertEquals(median, 20)
	lu.assertEquals(samples, 3, "only records carrying the field may be counted")
end

function TestBenchMedian:testIgnoresNonNumericValues()
	local store = { { loadMs = 10 }, { loadMs = "40" }, { loadMs = 20 } }

	lu.assertEquals(self.ns.BenchMedian(store, "loadMs"), 15)
end

function TestBenchMedian:testConsidersOnlyTheMostRecentSamplesWhenCountIsGiven()
	local store = Store({ 100, 100, 100, 10, 20, 30 })

	lu.assertEquals(self.ns.BenchMedian(store, "loadMs", 3), 20,
		"a count must window from the newest end, not the oldest")
end

function TestBenchMedian:testReportsNothingWithNoUsableSamples()
	local median, samples = self.ns.BenchMedian({ { memKB = 1 } }, "loadMs")

	lu.assertNil(median)
	lu.assertEquals(samples, 0)
end

function TestBenchMedian:testToleratesAnAbsentStore()
	local median, samples = self.ns.BenchMedian(nil, "loadMs")

	lu.assertNil(median)
	lu.assertEquals(samples, 0)
end

-------------------------------------------------------------------------------

TestSummarizeBench = {}

function TestSummarizeBench:setUp()
	self.ns = NewNamespace()
end

function TestSummarizeBench:testReportsMediansAndSampleCounts()
	local store = {
		{ loadMs = 40, memKB = 900, luaKB = 5000 },
		{ loadMs = 20, memKB = 700, luaKB = 5100 },
		{ loadMs = 30, memKB = 800, luaKB = 5200 },
	}

	local summary = self.ns.SummarizeBench(store)

	lu.assertEquals(summary.samples, 3)
	lu.assertEquals(summary.measured, 3)
	lu.assertEquals(summary.loadMs, 30)
	lu.assertEquals(summary.memKB, 800)
	lu.assertEquals(summary.luaKB, 5100)
	lu.assertEquals(summary.latest.loadMs, 30, "latest must be the newest record, not the best")
end

function TestSummarizeBench:testHandlesAnEmptyStore()
	local summary = self.ns.SummarizeBench({})

	lu.assertEquals(summary.samples, 0)
	lu.assertEquals(summary.measured, 0)
	lu.assertNil(summary.loadMs)
	lu.assertNil(summary.latest)
end

function TestSummarizeBench:testIsReachableFromTheGlobalAddonObject()
	-- The readback path the measurement protocol actually uses: /dump OvershieldsReforged:Bench()
	self.ns = NewNamespace()
	_G.OvershieldsReforgedBench = { { loadMs = 12 }, { loadMs = 16 } }

	local summary = OvershieldsReforged:Bench()

	lu.assertEquals(summary.loadMs, 14)
	_G.OvershieldsReforgedBench = nil
end
