local _, ns = ...

--- Opens the load-time bracket. `Benchmark.lua` closes it.
--
-- This file has to be the *first* entry in the TOC, above `embeds.xml`. The libraries in
-- embeds.xml are the bulk of what the Ace3 removal is meant to delete, so a bracket that
-- starts at Constants.lua — where the addon's own files begin — would measure everything
-- except the thing under test and report a near-zero difference.
--
-- It deliberately defines nothing else. Constants.lua still owns the API aliases; this
-- runs ahead of it only because a timestamp needs no dependencies.
--
-- Frozen: the before/after comparison is only valid while both builds measure the same
-- span. Moving either probe restarts the series. See UI_REDESIGN_PLAN.md §6.
ns.loadStartedAt = debugprofilestop()
