# Architecture

How Overshields Reforged is put together, and the handful of rules that keep it that way.
Read this before moving code between files.

## What the addon does

Blizzard's compact raid/party frames draw damage-absorption shields, but stop telling you
how much absorb is left once a unit is at full health. This addon hooks Blizzard's
heal-prediction update, draws its own absorb and overlay bars over the affected frames, and
hands the frames back to Blizzard untouched whenever it stops managing them.

## The pipeline

One hook fires a lot, so the work is batched rather than done inline:

```
CompactUnitFrame_UpdateHealPrediction  (Blizzard, hooked in Core.lua)
            │
            ▼
      FrameDiscovery ──► UpdateQueue ──► FrameUpdate ──► AppearanceManager
    which frames?        when to run?    what does this   how is a bar
                                         frame need?      painted?
            │                                 │
            └──────────► FrameRegistry ◄──────┘        BarLifecycle
                         what do we own?                giving frames back
```

`FrameDiscovery` finds candidate frames and queues them. `UpdateQueue` batches them onto a
single `OnUpdate` pass, with retries for frames whose health bar isn't built yet.
`FrameUpdate` decides what each frame needs — early exit, defer to Blizzard's own bars, or
draw ours. `AppearanceManager` does the painting. `FrameRegistry` tracks which frames have
bars; `BarLifecycle` restores frames to vanilla when we let go of them.

## Files

Load order below matches the TOC. Nothing here should exceed ~300 lines; if a file grows
past that, it has probably taken on a second job.

| File | Lines | The question it answers |
|---|---|---|
| `LoadProbe.lua` | 15 | when did this addon start loading? |
| `Constants.lua` | 25 | which WoW globals do we alias for speed? |
| `Addon.lua` | 113 | what is the addon object, and when do its lifecycle methods run? |
| `Settings.lua` | 145 | where do settings live, and who cares when they change? |
| `Instrumentation.lua` | 26 | who, if anyone, is listening to diagnostics? |
| `Utilities.lua` | 31 | is this frame safe to touch; is this setting on? |
| `BarLifecycle.lua` | 197 | how do we hand a frame back to Blizzard? |
| `SettingsImport.lua` | 42 | how do settings survive the renamed folder? |
| `Core.lua` | 62 | the lifecycle methods, the Blizzard hook, event wiring |
| `UnitContext.lua` | 43 | is this unit party, raid, or pet? |
| `Hibernate.lua` | 125 | should we be doing anything at all right now? |
| `ShieldState.lua` | 63 | shielded, overshielded, or neither? |
| `AnchorStrategy.lua` | 37 | where does a bar sit for a given anchor mode? |
| `ProfileDefaults.lua` | 36 | what does a fresh profile look like? |
| `ProfileMigration.lua` | 61 | how does an old saved profile become a current one? |
| `GlowTextureCatalog.lua` | 58 | which glow textures do we offer? (data only) |
| `OptionsDropdowns.lua` | 79 | what goes in the texture dropdowns, incl. LibSharedMedia? |
| `Options.lua` | 261 | the AceConfig schema and database setup |
| `ChatCommands.lua` | 108 | `/osr` handling |
| `FrameRegistry.lua` | 102 | which frames have bars, and how are they released? |
| `UpdateQueue.lua` | 145 | batching, retries, and the OnUpdate driver |
| `FrameUpdate.lua` | 203 | what does this one frame need? |
| `FrameDiscovery.lua` | 133 | which frames are worth processing? |
| `AppearanceManager.lua` | 286 | how is a bar actually painted? |
| `Preview.lua` | 151 | what would these settings look like on a real frame? |
| `Debug.lua` | 410 | alpha-only counters and diagnostics window |
| `Benchmark.lua` | 195 | what did this build cost to load, and how does that compare? |

## Rules that are easy to break by accident

### 1. Every file shares one namespace table

Each file starts `local _, ns = ...` and hangs its exports off `ns`. Because function
bodies resolve `ns.Foo` at *call* time, not load time, TOC order mostly doesn't matter —
by the time anything runs, every file has loaded.

The exceptions are statements that execute *during load*:

- **`LoadProbe.lua` must be the very first entry, above `embeds.xml`.** It opens the
  load-time bracket; starting any lower measures everything except the libraries. See
  rule 7.
- **`Constants.lua` must load before anything that builds a frame during load.** That is
  `Addon.lua`, `Hibernate.lua`, `FrameRegistry.lua`, `UpdateQueue.lua` and `Benchmark.lua`,
  which each call `ns.CreateFrame(...)` in their main chunk. It no longer has to be *first*,
  only ahead of those.
- **`Instrumentation.lua` must load before `Debug.lua`.** `Debug.lua` attaches itself as
  the instrumentation sink at load time.
- **`Addon.lua` must load before `Core.lua`, `Options.lua`, `ChatCommands.lua` and
  `Benchmark.lua`.** It publishes the global `OvershieldsReforged`; all four hang methods off
  that global, or read it, while their own file is still executing. `Options.lua` has no
  guard and fails hard if this is violated; a test asserts the TOC order. This rule used to
  name `Core.lua`, back when `AceAddon:NewAddon` ran there.
- **`Settings.lua` must load before `Hibernate.lua` and `FrameDiscovery.lua`.** Both
  register a change listener in their main chunk. See rule 5.
- **`Benchmark.lua` must be the last entry**, below the alpha-gated `Debug.lua`, so that an
  alpha build and a release build measure the same span.

### 2. Alpha-only code is stripped at packaging time

Diagnostics are wrapped in `--@alpha@` / `--@end-alpha@`. The packager comments those
blocks out for non-alpha releases, so they cost nothing in a normal build — but it also
means **a local declared inside such a block cannot be referenced outside it**. That would
parse fine and then read as a nil global in release builds only. `Debug.lua` is likewise
excluded from the TOC outside alpha.

Note that keyword directives strip *lines*, never *files*: a file whose TOC entry is
commented out still ships in the zip, it just never loads.

**`AceGUI-3.0` must not be alpha-gated, despite `Debug.lua` being its only direct
consumer.** `AceConfigDialog-3.0` — which builds the options panel — calls
`LibStub("AceGUI-3.0")` at load time without the silent flag, and LibStub raises an error
when the library isn't registered. For the same reason AceGUI must be included *before*
AceConfig in `embeds.xml`. Loading it later appears to work only because LibStub is shared
across addons and another Ace3 addon has usually registered AceGUI first; on a clean
install with no other Ace3 addon, it errors. `tests/toc_spec.lua` asserts both rules.

### 3. Pipeline code never calls `Debug` directly

It calls `ns.Emit("eventName")`, which is a no-op unless something registered a handler.
`Debug.lua` registers one and decides how each event is recorded. Adding an event means
adding it to `Debug.lua`'s `counters` table too — an unknown event name is a nil-arithmetic
error in alpha builds. `tests/debug_sink_spec.lua` checks every emitted name against the
real sink.

### 4. Anchor modes are defined in two places on purpose

`ProfileMigration.lua` holds the user-facing *labels*; `AnchorStrategy.lua` holds the
positioning *handlers*. Presentation and behaviour legitimately live apart, but the key
sets must not drift — a label with no handler silently falls back to default positioning.
`TestAnchorModeCoverage` fails if they diverge.

### 5. Nothing reads `db.profile` except the seam

`Settings.lua` owns the active profile. Pipeline code calls `ns.Settings.Profile()` once per
hook fire, batch cycle or full refresh and passes the table down; single settings are read
with `ns.Settings.Get(key)` and written with `ns.Settings.Set(key, value)`. The only file
that still touches `OvershieldsReforged.db.profile` is `Options.lua`, at the two points where
it binds the seam — creating the database, and switching profile.

That is what makes the data layer swappable: replacing AceDB later means changing who calls
`Bind`, and nothing else. Reaching around it re-creates the coupling that made it worth
building.

Two kinds of listener, and the difference is load-bearing:

- `OnChangedNow` runs synchronously on every change. `Hibernate.lua` uses it, because the
  frame-scope toggles decide whether the addon should run at all and every deferred listener
  downstream checks `ns.hibernating`.
- `OnChanged` coalesces onto the last change in a burst. `FrameDiscovery.lua` uses it to
  repaint every visible frame; dragging a colour picker writes once per mouse movement.

The coalescing window used to be a private debounce inside `Options.lua`, which meant a
setting changed from anywhere else refreshed nothing. `tests/settings_spec.lua` covers the
ordering and the coalescing; a mutation that collapses the two lists into one fails it.

### 6. The preview is not a mock

`Preview.lua` builds a replica compact unit frame for the options panel, and paints it by
calling the pipeline's own functions — `ApplyAnchorStrategy`, `ShouldUseNativeVisualOnly`,
`ApplyAppearanceToBar` and friends. **Nothing in it may draw a shield bar by hand.** A
hand-drawn approximation drifts from the real thing within two releases, and a preview that
lies is worse than no preview; painting through the same functions makes drift impossible
rather than merely unlikely.

Two consequences that look like tidying opportunities and are not:

- The replica is **not** registered in `ns.absorbCache` / `ns.overlayCache`. Those mean
  "frames we took over from Blizzard and owe back", which the preview is not, and
  `CleanupStaleCacheEntries` walks them looking for a `displayedUnit` — a preview parked
  there would be released out from under the panel every five seconds.
- It follows the `ShouldUseNativeVisualOnly` branch. In that mode the addon stops drawing and
  Blizzard's own bars show through, and skipping it would misrepresent the default anchor
  setting — the one users find hardest to reason about, and the reason the preview exists.

`tests/preview_spec.lua` drives every anchor mode against both shield states, and separates
the two paint paths by their caching behaviour: the native entry points clear the style cache
and re-apply every render, the custom ones don't.

### 7. The load bracket is frozen

`LoadProbe.lua` reads the clock; `Benchmark.lua` reads it again and stores the difference.
Those two statements exist to compare one build against another, which only works while both
builds measure the same span — so **moving either end, or changing what sits between them,
restarts the series and invalidates every sample already recorded.**

Two consequences that are easy to trip over:

- Neither probe may be wrapped in `--@alpha@`. Stripping them would remove the measurement
  from exactly the builds worth measuring (rule 2), and the packaged release is what users
  actually run.
- Samples land in `OvershieldsReforgedBench`, a saved variable of its own, not in
  `OvershieldsReforgedDB`. `/osr reset` empties the AceDB store, profile switches move data
  around inside it, and the data layer itself is scheduled to change — a separate table
  survives all three.

The *readers* are not frozen. `ns.BenchMedian`, `ns.SummarizeBench` and
`OvershieldsReforged:Bench()` only present what was already recorded, so changing how the
numbers are displayed is safe; changing how they are measured is not.

### 8. `OldSettings` ships under the old folder name

The addon's folder used to be called `Overshields_Reforged`. The game names the settings file
after the folder and only reads it if that folder is installed, so a release contains a second,
empty addon with the old name. `move-folders` in `.pkgmeta` puts it there. If someone updates by
hand, its TOC also replaces the old one, so that the old version stops loading.

`SettingsImport.lua` loads it once, when there are no settings under the new name.

- `/osr reset` stores an empty table instead of nil. With nil, the next start would import the
  old settings again.
- Both TOCs need the same `Interface` and `SavedVariables` lines. `tests/toc_spec.lua` checks this.
- After a few releases, remove the `OldSettings` folder, its `move-folders` entry,
  `SettingsImport.lua` and their tests. Players who update later than that start with default
  settings.

## Accepted compromises

Some modules reference each other in both directions: `FrameRegistry` ↔ `UpdateQueue`,
`FrameRegistry` ↔ `BarLifecycle`, `FrameRegistry` ↔ `AppearanceManager` (via the style
cache), and `UpdateQueue` ↔ `FrameDiscovery`. These resolve at call time through the shared
namespace, so they work, and breaking them would mean dependency-injection ceremony that
isn't worth it at this size. They are known, not accidental.

`AppearanceManager.lua` is the largest file and the one most likely to need splitting next
if it grows.

## Tests

```sh
lua tests/run_tests.lua
```

See `tests/README.md` for running details. Two conventions matter when adding to the suite:

- **A spec's `FILES` list is a dependency declaration.** If the module under test calls an
  `ns.*` function defined elsewhere, that file belongs in the list — and moving a function
  between files will break the list of every spec that transitively needs it. That is the
  suite doing its job, not a nuisance.
- **Mutation-test new specs before trusting them.** Break the thing the spec is meant to
  protect, confirm it fails, and confirm the mutant still *parses* first — a file that
  doesn't compile makes every test fail and proves nothing about the assertions. Apply
  mutations **one at a time**: two at once can cancel out, and a passing test then looks
  like coverage when it's actually interference.
- **Assert behaviour before counters.** Instrumentation is stripped from release builds, so
  a `Debug.counts` assertion placed *before* a behavioural one hides it whenever the
  stripped build is exercised. Put the counter check last, where it can't mask anything.
- **Don't depend on alpha-only functions for load-bearing assertions.** `GetStyleCacheSize`
  and friends don't exist in a stripped build; guard such checks with `if ns.Foo then`.
