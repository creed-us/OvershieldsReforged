# UI & Options Redesign Plan

**This plan is complete and kept for reference only.** The addon now has its own options window, and all libraries are gone. The shield code was rewritten too, which the plan didn't include. The files and commands named below no longer exist. See `ARCHITECTURE.md` for how the addon works now.

A plan for replacing the options surface, a decision matrix for the Ace3 dependency, and a
scoped proposal for diagnostics. Read `ARCHITECTURE.md` first — this document assumes its
vocabulary and keeps its rules.

**Decided:** Option C, §4. **Done:** Phases 0–3 — the measurement probe (§6.1), the
scaffolding replacement (§5), the settings seam, and the preview surface (§7). Phase 4, the
panel itself, is next.

Scope: the options UI, the settings-access seam behind it, and the debug window. The shield
pipeline (`FrameDiscovery` → `UpdateQueue` → `FrameUpdate` → `AppearanceManager`) is not
being rewritten. It is the part of this addon that works.

---

## 1. Where we are

Measured from the working tree, not estimated:

| | Lines | Bytes |
|---|---:|---:|
| Addon code (all root `.lua`) | 2,522 | — |
| `Libs/` total | 12,899 | 407,284 |
| — of which exist only to draw options | 10,828 | 330,616 |

These are the pre-Phase-1 figures, kept as written because §4's matrix is scored against
them. Phase 1 has since removed AceAddon, AceConsole and AceEvent, taking `Libs/` to
368,313 bytes.

The options-only share is **AceGUI-3.0 (7,109 lines / 202 KB)**, **AceConfig-3.0 (3,263 /
100 KB)** and **AceDBOptions-3.0 (456 / 21 KB)**. That is 84% of the library lines and 81%
of the library bytes, parsed at login by every user, on behalf of a panel most of them open
once and never reopen.

How much of Ace3 the addon actually uses, by call site:

| Library | Bytes | Call sites in our code |
|---|---:|---|
| AceGUI-3.0 | 202 KB | `Debug.lua` only (alpha-stripped); AceConfigDialog is the real consumer |
| AceConfig-3.0 | 100 KB | 3 calls in `Options.lua` |
| AceDBOptions-3.0 | 21 KB | 1 call in `Options.lua` |
| AceAddon-3.0 | 25 KB | `NewAddon` + `OnInitialize`/`OnEnable` |
| AceDB-3.0 | 27 KB | `New` + 3 profile callbacks |
| AceConsole-3.0 | 8 KB | 2 `RegisterChatCommand`, 14 `Print` |
| AceEvent-3.0 | 5 KB | **none** — mixed in, never called. Every event frame in the addon is a raw `CreateFrame` |
| CallbackHandler-1.0 | 8 KB | none directly; AceDB requires it |
| LibStub | 2 KB | the loader for all of the above |

### What this costs, honestly

It costs **nothing in the hot path**. Worth stating plainly before any of the rest, because
it is the claim most likely to be assumed and it is false:

- `AceDB` copies defaults into the saved table with `rawset` (`copyDefaults`, AceDB-3.0.lua
  ~line 88). Metatable indirection only appears for `*`/`**` wildcard defaults, which
  `ProfileDefaults.lua` does not use. Every `profile.anchorModeShielded` read in the hook is
  already a plain table lookup.
- No Ace library runs an `OnUpdate` or ticker except while the options window is open.
- Nothing in `Core.lua`'s `hooksecurefunc` path touches an Ace code path.

So removing Ace3 will not make shields draw faster. What it changes is **login cost,
resident memory, options responsiveness, and how much of our user-facing behaviour we
control.** Those are the axes the matrix scores, and the weights reflect it.

The costs that are real:

1. **Login.** 323 KB of Lua compiled on every login for a panel that may never open.
2. **Resident memory.** AceGUI keeps widget pools and a registry alive for the session.
3. **Options responsiveness.** `AceConfigDialog` rebuilds its widget tree on refresh.
   `Options.lua:31` already carries a 10 ms debounce with the comment *"to prevent perf.
   tank while changing appearance in options"* — that debounce is a symptom, not a fix.
4. **A load-order footgun we have already hit.** `ARCHITECTURE.md` §2 documents that
   AceGUI must be embedded before AceConfig and must not be alpha-gated, or a clean install
   with no other Ace3 addon errors at load. That bug cost real time and is purely a
   consequence of depending on LibStub-shared libraries.
5. **A hard ceiling on the UX.** `AddToBlizOptions` lives inside Blizzard's Settings frame.
   It cannot be moved, cannot host a live preview, and cannot be styled. The three things
   this redesign is for are the three things AceConfig structurally cannot do.

---

## 2. The decision is four decisions

"Ace3 or not" is not one switch. Ace3 is five independent libraries that happen to share a
prefix, and the right answer differs per layer. Scoring them as one block is how projects
end up rewriting a perfectly good database in order to get a movable window.

| Layer | What it does for us | Decision |
|---|---|---|
| **Config UI** — AceConfig, AceGUI, AceDBOptions | Turns a schema table into a panel | The real decision. §4 |
| **Data** — AceDB, CallbackHandler | Profiles, defaults, saved-variable shape | §5 |
| **Scaffolding** — AceAddon, AceEvent, AceConsole | Lifecycle, events, slash commands, `Print` | §5 |
| **Loader** — LibStub | Registry for the above | Follows whatever survives |

---

## 3. Criteria and weights

Performance first, independence second, build cost as a visible tiebreaker rather than a
hidden one. Weights sum to 100; scores are 1–5 per criterion.

| # | Criterion | Weight | What a 5 looks like |
|---|---|---:|---|
| P1 | Login / parse cost | 25 | Nothing compiled that the user may never use |
| P2 | Resident memory when options are never opened | 20 | No pools, registries or widget trees alive |
| P3 | Options-open and interaction responsiveness | 15 | Targeted updates; no full-tree rebuild, no debounce needed |
| P4 | Hot-path CPU (per-frame pipeline) | 5 | Zero involvement — **all four options score 5 here** |
| I1 | Third-party version and behaviour risk | 15 | No shared-registry library can change under us |
| I2 | Control over the user experience | 10 | Movable, previewable, styleable, ours to change |
| B1 | Build and maintenance cost | 10 | Already exists, or trivially small |

P4 carries a weight of 5 and every option scores 5. It is in the table on purpose: it
documents that the pipeline is out of scope and that no option here can claim a frame-time
win. Deleting the row would leave that assumption unstated.

### Hard requirements (gates)

Weighted scores can rank an option first while it fails the brief. These are pass/fail and
are applied **before** scoring:

- **G1 — Movable window.** The user positions it; the position persists.
- **G2 — Live preview.** The panel shows what a setting does to a shield bar, in place.
- **G3 — No regression in settings durability.** Existing SavedVariables keep working, with
  no user-visible migration.

---

## 4. Matrix: the config UI layer

| | **A.** Keep AceConfig + AceGUI | **B.** Blizzard Settings API only | **C.** In-house panel, one folder | **D.** In-house panel, LoadOnDemand sibling addon |
|---|:--:|:--:|:--:|:--:|
| **G1 Movable** | ✗ fixed inside Settings | ✗ fixed inside Settings | ✓ | ✓ |
| **G2 Preview** | ✗ no canvas in the schema | ✗ canvas category only, no widget interop | ✓ | ✓ |
| **G3 Durability** | ✓ | ✓ | ✓ | ✓ |
| **Gate result** | **FAIL** | **FAIL** | pass | pass |
| P1 Login (25) | 1 — 323 KB always | 5 — zero libs | 5 — ~40 KB, ~1% of today | 5 |
| P2 Memory (20) | 2 — pools + registry resident | 5 | 5 — frames built on first open | 5 |
| P3 Responsiveness (15) | 2 — tree rebuild; we debounce to survive it | 4 — native, coarse refresh | 5 — we choose what re-renders | 5 |
| P4 Hot path (5) | 5 | 5 | 5 | 5 |
| I1 Version risk (15) | 2 — LibStub-shared; already bit us once | 3 — Blizzard's API, Blizzard's schedule | 5 — basic frame API only | 5 |
| I2 UX control (10) | 1 | 1 | 5 | 5 |
| B1 Build cost (10) | 5 — exists | 4 — small | 2 — ~1,800 lines + test harness work | 1 — that, plus a second TOC and packager `move-folders` |
| **Weighted / 500** | **210 (42%)** | **405 (81%)** | **470 (94%)** | **460 (92%)** |

**Read the gates before the scores.** Option B scores 81% and is eliminated anyway: the
Blizzard Settings API is an excellent, genuinely free way to render checkboxes and
dropdowns, and it cannot produce a movable window with a live preview. If those two
requirements were ever dropped, B becomes the obvious answer and this matrix should be
re-run. That is the single most useful thing this table encodes.

**C beats D because at our size they are indistinguishable on every performance axis.**
A LoadOnDemand sibling addon exists to keep a large options payload out of login. Our
payload is ~40 KB. Deferring 40 KB buys nothing measurable, and costs a second TOC, a
`move-folders` block in `.pkgmeta`, a cross-addon load path, and a second target for the
test harness. Build the panel in one folder with **deferred construction** — the files parse
at login, but no frame is created until the user opens the window. Revisit D only if the
panel's source passes roughly 150 KB, which for four pages it will not.

**Verdict: C.**

### If the weights were different

The ranking is more robust than expected, and the two places it moves are both informative:

- **The status quo (A) only wins if build cost outweighs everything else combined.**
  Solving for it: A overtakes C at a B1 weight above ~97, against the other six criteria's
  combined 90. Raising B1 to 40 is not enough — A still trails C by 530 to 360. That is the
  honest shape of the do-nothing argument. It is not that Ace3 performs acceptably; it is
  that *not doing the work* would have to be worth more than every performance and
  independence gain put together. Which is a legitimate position to hold, just not one the
  performance case supports.
- **Drop the gates and B nearly wins.** With G1 and G2 removed and I2 (UX control) weighted
  at zero, C still edges B by 5 points, on responsiveness and version risk. B overtakes it
  as soon as build cost is weighted above ~23. Read plainly: *if a movable window with a
  live preview is not actually required, the native Settings API is the right answer and
  this document is unnecessary.* Confirm those two requirements are real before committing
  ~1,800 lines to them — that is the cheapest check available here.

---

## 5. The other three layers

| Layer | Verdict | Reasoning |
|---|---|---|
| **AceAddon + AceEvent + AceConsole** (39 KB, 1,021 lines) | **Done** — Phase 1 | AceEvent has zero call sites. AceConsole is 2 slash registrations and 14 `Print`s. AceAddon is `NewAddon` plus a two-phase init we already drive off `PLAYER_LOGIN`. All three replace with ~70 lines. Best removed-to-written ratio in the project, and independent of the UI work — it can land first, on its own, with its own tests. |
| **AceDBOptions** (21 KB) | **Replace with the UI** | It exists to feed AceConfig. Our Profiles page replaces it at ~150 lines. |
| **AceDB + CallbackHandler + LibStub** (38 KB, 1,050 lines) | **Keep** | It does real work: profile keys per character/class/spec, copy/reset/delete, default-stripping at logout so SavedVariables stay small. No hot-path cost (§1). Replacing it is ~250 lines *and* puts every existing user's settings at risk for zero measurable gain — G3 says don't. Note for later: the AceDB saved format is a plain nested table, so an in-house store can be made byte-compatible and swapped with no user migration whenever the release-engineering case for a zero-dependency addon becomes worth it. That option stays open; it just isn't this project. |

Net if the recommendation is followed in full:

```
removed   AceGUI + AceConfig + AceDBOptions + AceAddon + AceConsole + AceEvent
          11,849 lines / 361 KB   (91% of embedded library bytes)
kept      AceDB + CallbackHandler + LibStub
           1,050 lines /  37 KB
written   panel, widgets, pages, preview
          ~1,800 lines
```

---

## 6. Measuring before and after

The numbers in §1 are file sizes. File sizes are not performance. This section is the
protocol for turning the claim into something checkable, and it has to be built and run
**before Phase 1 touches anything** — a baseline taken after the first library comes out is
not a baseline.

### 6.1 The probe

Four values, recorded by the addon itself rather than read off a stopwatch. Manual protocols
get skipped at reload nine of ten.

**Built.** `LoadProbe.lua` (TOC entry 1, above `embeds.xml`) and `Benchmark.lua` (final TOC
entry, below the alpha-gated `Debug.lua`), with `tests/benchmark_spec.lua` covering the store
and the bracket. `ARCHITECTURE.md` rule 5 records the freeze constraint.

**Load time.** `debugprofilestop()` returns high-resolution milliseconds and needs no CVar.
`LoadProbe.lua` records it, `Benchmark.lua` subtracts.

The start probe **must sit above `embeds.xml`**. Bracketing from `Constants.lua`, which is
where the TOC's own files begin, measures everything except the 361 KB of libraries being
removed — it would report a near-zero delta and look like a disproof.

The end probe needs its own file rather than a line appended to `Debug.lua`, because
`Debug.lua` is alpha-gated and would take the measurement out of exactly the builds worth
measuring. For the same reason, neither probe sits inside `--@alpha@` markers.

**Memory.** `UpdateAddOnMemoryUsage()` then `GetAddOnMemoryUsage(index)`, resolving the index
by walking `C_AddOns.GetNumAddOns()` and matching the name. Sample at a fixed point — ten
seconds after `PLAYER_ENTERING_WORLD` — and again immediately after the options panel is
opened once, which is where AceGUI allocates its widget tree. Record `collectgarbage("count")`
alongside it as a cross-check on total Lua heap.

**Options open.** `debugprofilestop()` around `OvershieldsReforged:OpenOptions()`, first open
and second open separately. Cold build versus warm reuse are different numbers and the first
is the one users feel.

**Hot path.** `/osr bench <n>` drives `ns.ProcessQueuedFrame(frame, profile)` directly over
the cached frames, `n` times, timed with `debugprofilestop()`. Not
`UpdateAllFrameAppearances` — that only discovers and queues, and the painting it is supposed
to be measuring happens on a later `OnUpdate`.

Samples append to a capped list (fifty entries, about five runs) in **their own saved
variable**, not the AceDB store:

```lua
OvershieldsReforgedBench = { { loadMs, memKB, luaKB, version, client, build, toc, at }, ... }
```

`/osr reset` nils `OvershieldsReforgedDB`, profile switches move data around inside it, and
the data layer is itself scheduled to change across these phases. A separate table survives
all three.

**Reading it back needs no command.** `ns` is file-local and unreachable from chat, so
`Benchmark.lua` mirrors onto the global addon object:

```
/dump OvershieldsReforged.loadMs      this session's load time, ms
/dump OvershieldsReforged:Bench()     medians across the stored samples
/dump OvershieldsReforged:Bench(10)   medians across the last ten only
/dump OvershieldsReforgedBench        the raw records
```

Three things are still outstanding, and none of them blocks Phase 1:

| | Status |
|---|---|
| `/osr bench` -- the hot-path control | Not built. Worth pulling forward, since §6.3's control has no manual equivalent, but it can land any time before Phase 5 |
| Options-open timing | Not built. A `debugprofilestop()` bracket around `OpenOptions()`; cheapest in Phase 4, when both panels exist and can be timed against each other |
| `/osr report` | Not built, and not needed here -- `Bench()` already returns the medians. It belongs with Phase 6's Tier 0 diagnostics |


### 6.2 What has to hold still

The measurement design matters more than the tools. In rough order of how badly each one
distorts the result:

- **Measure on a clean WoW profile with only this addon enabled.** LibStub bills a shared
  library to whichever addon loads it *first*. On a normal account, another Ace3 addon has
  usually already paid for AceGUI, so `GetAddOnMemoryUsage` bills us nothing for it and the
  saving looks like zero. Run the real addon set separately as a sanity check that nothing
  regressed in practice, but take the headline numbers from the clean profile.
- **Interleave the builds.** A/B/A/B, not ten of A then ten of B. Background OS load drifts
  over twenty minutes and a blocked run will otherwise land entirely on one side.
- **Discard the first reload after launching the client.** Cold file cache makes it an
  outlier every time.
- **Report the median of ten, with min and max.** Never the mean — one GC hitch destroys it.
- **Same character, same quiet zone, same UI scale, same graphics settings.** A capital city
  full of other players is not a fixed environment.
- **Keep the enabled addon list identical**, down to the individual addon. The baseline ran
  with `OvershieldsReforged`, `!BugGrabber` and `BugSack`; changing that set moves which
  addon LibStub bills for a shared library, which shifts `memKB` for reasons unrelated to the
  change being measured. §6.6 works through the specific case.
- **Record the client build number.** A patch landing mid-experiment voids the baseline.
- **Freeze the probe.** It must exist unchanged in both builds, so it lands on `main` first
  and is not edited again. If it changes, the series restarts.
- **Compare like-stripped builds.** Phases 1–5 can be measured from the working tree, since
  the `--@alpha@` blocks are identical on both sides. Phase 6 moves those markers, so it gets
  its own baseline rather than being compared against this one.

### 6.3 Expected results, and what would disprove them

Written down in advance, because a threshold chosen after seeing the data is not a threshold.

| Measurement | Hypothesis | Disproved if |
|---|---|---|
| Load time | ~8–11 ms faster (**revised down** — see below) | Median improvement under 5 ms |
| Memory at login | 350–650 KB lighter (**narrowed** — see below) | Under 100 KB |
| Options first open | Noticeably faster; the 10 ms debounce in `Options.lua:31` becomes unnecessary | No measurable change |
| Hot-path bench | **No change** — this is a control, not a win | Moves more than ±5% in either direction |

**The load-time row was revised after the baseline came in, and that is worth recording
rather than quietly editing.** The original estimate here was 15–60 ms, extrapolated from
source size. The measured total for the *entire* addon — every file plus all 407 KB of
libraries — is 13.79 ms, so a saving of 15 ms was never available. Removing 361 KB of roughly
497 KB total is about 73% of the bytes; if parse cost tracked bytes exactly that would be
~10 ms, and it won't track exactly, because AceGUI registering widget constructors and
AceConfig building its registry do real work at load beyond being parsed. Hence 8–11 ms.

The 5 ms disproof threshold stays where it was, which now makes it a much tighter test than
it looked when it was written. That is the baseline doing its job: one of the two performance
predictions was wrong by 2–5× and we know before spending the effort rather than after.

**The memory row moved the other way**, narrowed rather than cut. §6.6 confirms the baseline
profile gives us clean attribution — every library being removed registers under our name, so
its runtime tables really are inside the measured 867.6 KB. Removing 361 KB of roughly 497 KB
of source is 73% of it; straight proportionality would say ~630 KB, which over-credits, since
our own frames, caches and profile table don't scale with source bytes. 350–650 KB. Both
revisions come from the baseline as an *input*; neither is a threshold moved after seeing a
result.

What it means for the decision: **the login-cost argument is materially weaker than the file
sizes implied.** Eight milliseconds off a login is real but nobody perceives it. The case for
Option C rests more on the §4 gates — the movable window and the live preview that nothing
else can deliver — and on independence, than on login time. That is still a sound case; it is
just a different one from the one the byte counts suggested, and the commit message should
say so.

The hot-path row moving at all is a signal to stop: Phases 1–5 are not supposed to touch the
pipeline, so a change there means something was altered that wasn't meant to be.

### 6.4 Consequences for the existing tests

Inserting `LoadProbe.lua` at TOC position 1 breaks
`TestTocLoadOrder:testConstantsLoadsFirst`, which asserts `order[1] == "Constants.lua"`. The
rule that assertion actually protects is *Constants before anything that calls
`ns.CreateFrame` during load* — which is `UpdateQueue.lua`, `FrameRegistry.lua` and
`Hibernate.lua`. Rewriting it as three `assertBefore` calls is both truer to the constraint
and survives the probe. `ARCHITECTURE.md` §2 carries the same over-strong wording and needs
the same correction.

### 6.5 A guard so the win can't quietly evaporate

Two cheap specs, running in the existing CI:

- Total bytes under `Libs/` stays below a ceiling, set just above whatever survives Phase 5.
- After Phase 5, no `LibStub("AceConfig-3.0")`, `LibStub("AceGUI-3.0")` or
  `LibStub("AceDBOptions-3.0")` call remains outside `Libs/`.

Neither needs a client, and together they make a silent re-introduction impossible.

### 6.6 Baseline Measurements

Ten reloads, medians. Pre-Phase-1, working tree.

| | Median | Note |
|---|---:|---|
| `loadMs` | 13.79 | Whole addon, `LoadProbe` → `Benchmark`, libraries included |
| `memKB` | 867.6 | This addon's attributed footprint, 10 s after entering the world |
| `luaKB` | 102,168.2 | Whole-UI Lua heap, cross-check only |
| samples | 10 of 10 | Every sample carried every field |

Two caveats attached to these numbers.

**`memKB` drifts upward across a run, and some of that is the instrument.** Every reload
appends one record to `OvershieldsReforgedBench`, that table is loaded into memory at the next
login, and its memory is attributed to this addon — so the tenth sample is carrying nine
earlier records the first one never had. At roughly 0.3–0.5 KB per record that is a few KB
across a ten-reload run, against an 867 KB base.

This does **not** invalidate the comparison, as long as both arms follow the same
wipe-then-ten-reloads protocol: the drift is identical on both sides and cancels in the
difference. It is why §6.1 opens with `/run OvershieldsReforgedBench = {}`.

It is worth confirming the size of the effect rather than assuming it, because anything left
over after the instrument is accounted for is a genuine leak. The discriminating test, about
two minutes:

1. `/run OvershieldsReforgedBench = {}`, reload, note `memKB`.
2. Reload nine more times without wiping, note `memKB` again.
3. `/run OvershieldsReforgedBench = {}`, reload, note `memKB` a third time.

If the third reading returns to the first, the growth was the bench table and there is nothing
to chase. If it stays high, something is retained across reloads and the caches in
`FrameRegistry` — `absorbCache` and `overlayCache` are strong-keyed by frame, unlike the
weak-keyed `styleCache` — are the first place to look.

**The attribution is clean.** Run on a profile with only `OvershieldsReforged`,
`!BugGrabber` and `BugSack` enabled. That matters because LibStub hands the first
registration to whichever addon loads first, and addons load alphabetically — so anything
`BugSack` claims first is billed to `BugSack`, not to us.

Checked rather than assumed. `BugSack` embeds AceComm-3.0, AceSerializer-3.0, LibDBIcon-1.0,
LibSharedMedia-3.0, LibStub, CallbackHandler-1.0 and LibDataBroker-1.1. `!BugGrabber` embeds
nothing. **None of AceGUI, AceConfig, AceDB, AceDBOptions, AceAddon, AceConsole or AceEvent
is claimed by either**, so every library this plan removes registers under our name and its
runtime tables are inside that 867.6 KB. The only overlap is LibStub and CallbackHandler,
which `BugSack` does claim first — and those two are the ones §5 keeps anyway.

So the memory row in §6.3 is testable across its full range, and the 102 MB heap reading is
explained: it is Blizzard's own UI, not ours.

**Keep those exact three addons enabled for the after-run.** Dropping `BugSack` would leave
us registering LibStub and CallbackHandler ourselves and being billed ~10 KB for them — a
systematic shift in `memKB` caused by the harness rather than by the change under test.

---

## 7. The panel

### Shape

One movable window. Left nav rail, content pane, preview band pinned above the content.

```
┌─ Overshields Reforged ───────────────────────────── ⚙ ✕ ┐
│ ┌────────────┐ ┌──────────────────────────────────────┐ │
│ │ Shields    │ │  PREVIEW                             │ │
│ │ Overshields│ │  ┌────────────────────────────────┐  │ │
│ │ Frames     │ │  │ replica compact unit frame     │  │ │
│ │ Profiles   │ │  └────────────────────────────────┘  │ │
│ │            │ │  [Unshielded][Shielded][Over] ── HP% │ │
│ │ Diagnostics│ ├──────────────────────────────────────┤ │
│ └────────────┘ │  SHIELD BAR                          │ │
│                │  Color      ▉        Texture  ▼      │ │
│                │  Blend      ▼        Reset           │ │
│                │  SHIELD BAR OVERLAY                  │ │
│                │  …                                   │ │
│                └──────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

- Four pages, plus Diagnostics when enabled. The current schema has three tabs and two of
  them are near-identical appearance groups; the nav rail makes that symmetry visible
  instead of hiding it behind tabs.
- Drag anywhere on the title bar. Position and scale persist in a **global** DB section, not
  per-profile — window placement is a property of the monitor, not the character.
- `UISpecialFrames` for Escape-to-close. Opens from `/osr`, and from a one-button canvas
  category registered with `Settings.RegisterCanvasLayoutCategory` so the
  Esc → Options → AddOns path documented in the README still lands somewhere.

### Preview parity is the load-bearing idea

The preview must not be a mock. A hand-drawn approximation of a shield bar will drift from
the real one within two releases, and a preview that lies is worse than no preview.

The preview is a real `StatusBar` pair parented to a replica health bar, painted by calling
**the same functions the pipeline calls**:

- `ns.ApplyAppearanceToBar(bar, glowVisible, profile)`
- `ns.ApplyAppearanceToOverlay(overlay, glowVisible, profile)`
- `ns.ApplyAppearanceToOverAbsorbGlow(glow, profile)`
- `ns.ApplyAnchorStrategy(bar, frame, healthBar, targetMode, healthTexture)`

Those already take everything they need as parameters — `AppearanceManager` accepts an
explicit `profile` argument and falls back to the global only when omitted, and
`AnchorStrategy` is pure positioning over passed-in frames. **The seam we need already
exists.** The preview constructs a plain table standing in for a compact unit frame, gives
it a real `healthBar`, and drives it. If the painting code changes, the preview changes with
it, because it is the painting code.

This makes the anchor-mode dropdowns comprehensible for the first time. Today a user picks
"Health Bar Left" from a list of four strings and gets a popup recommending a UI reload. In
the new panel they move a health-percentage slider and watch where the bar sits — which is
also the setting most likely to be misunderstood, since `ShouldUseNativeVisualOnly` means
one of the four choices hands rendering back to Blizzard entirely.

Preview controls: a three-way segmented control (Unshielded / Shielded / Overshielded) and a
health-percentage slider. Both are session state, never saved.

### Widget inventory

Deliberately short. This is the scoping decision that keeps the kit from becoming a second
AceGUI:

| Widget | Notes | Est. lines |
|---|---|---:|
| Window shell | movable, scale, close, Escape, deferred construction | 150 |
| Nav rail | four entries, page swap | 120 |
| Section header + row layout | one helper every page uses | 80 |
| Toggle | | 80 |
| Dropdown | thin wrapper over `MenuUtil`, plus texture-strip rows | 120 |
| Color swatch | thin wrapper over `ColorPickerFrame:SetupColorPickerAndShow` | 50 |
| Slider | preview health only in v1 | 80 |
| Button / segmented control | | 130 |
| Tooltip helper | | 50 |
| Scroll container | `ScrollUtil` / `WowScrollBox` wiring | 60 |
| Preview surface | §7, **built** in Phase 3 | — |
| Pages (4) | data-driven row definitions | 400 |

Roughly **1,300 lines** across ~10 files under a new `UI/` directory, each under the
~300-line ceiling `ARCHITECTURE.md` sets. Replaces `Options.lua` (261) and
`OptionsDropdowns.lua` (79).

The estimate came down from ~1,800 after checking what the current client actually ships.
`PixelUtil`, `MenuUtil`, `ColorPickerFrame:SetupColorPickerAndShow`, `ScrollUtil` /
`WowScrollBox` and `UISpecialFrames` are all present and in wide use, and between them they
cover the pixel-snapping helper, the dropdown and its menu, the colour picker, scrolling and
Escape-to-close — the four most expensive rows in the original table. Most hand-built widget
kits in this ecosystem predate those APIs; we don't have to.

### Deliberately not building

Named here so they get argued about now rather than added quietly later: global option
search; import/export strings; keybinding widgets; a theming or accent system; per-spec
overrides; conditional profiles; a minimap button (LibDBIcon is another embedded library —
expose a LibDataBroker object if asked, let the user's existing broker display it); a
resizable window; localization beyond an enUS string table.

The string table is the one exception worth doing on day one even with a single locale: the
new panel should read every user-facing string from one table rather than inlining literals.
It is free now and expensive to retrofit.

---

## 8. Diagnostics

Today: 410 lines, alpha-only, AceGUI window, fed by the `ns.Emit` seam in
`Instrumentation.lua`. The seam is the good part and survives unchanged. Two problems: the
window dies with AceGUI, and stripping it from release builds means a user reporting a bug
has nothing to send.

The question posed — bake it into live builds? — has a better answer than yes or no. Split
by what each tier actually costs when nobody is looking:

**Tier 0 — Always present, genuinely free.** Everything derivable *on demand* costs nothing
until asked, because nothing records it: absorb/overlay/style cache sizes, hibernate state
and source, queue depth, active anchor modes, frame counts by context, addon and client
version, whether `predictedHealth` is off (the top FAQ entry in the README), whether a
conflicting unit-frame addon is loaded. A `/osr report` command prints this as a
copy-pasteable block. **This is the highest-value item in this section and among the
cheapest in the plan** — it turns most bug reports into one paste, and it costs zero
runtime when unused.

**Tier 1 — Opt-in counters, near-free when off.** The few counters that must live in the hot
path (`hookFires`, `queueAdds`, batch size, `frameUpdates`) guarded by a **file-local
boolean upvalue**, not a table lookup and not a function call:

```lua
local diag = false                       -- upvalue, one per file
ns.RegisterDiagFlag(function(on) diag = on end)
…
if diag then ns.Emit("hookFires") end
```

Off, that is a local read and a branch — the cheapest thing the VM does, and unmeasurable
against a `hooksecurefunc` call that already fires on every heal-prediction update. It
satisfies the constraint directly: a user who does not opt in pays essentially nothing, and
we can say so with a profiler run rather than a shrug.

**Tier 2 — The full counter set and the window.** Every remaining `ns.Emit` site (the styling
applied/skipped ratios, retry accounting, pool paths) stays behind the same flag, and the
window itself is built with the new widget kit on first open. Keep it in release builds —
once Tier 1 exists, Tier 2 adds only its own source, and a diagnostics window a user can
actually open is worth far more than one only we can see.

Consequence worth accepting deliberately: the `--@alpha@` markers around emit call sites
come out, and `Debug.lua` joins the TOC unconditionally. `ARCHITECTURE.md` §2 and
`tests/debug_sink_spec.lua` both encode the current arrangement and will need updating. The
alpha-strip mechanism itself stays useful for anything genuinely developer-only.

---

## 9. Phases

Each phase is independently shippable and independently revertable. No phase leaves the
addon in a state that needs the next one to work.

| Phase | Work | Done when |
|---|---|---|
| **0. Baseline** | Build the §6 probe, land it on `main`, freeze it, run ten interleaved reloads on a clean profile | Four medians recorded in this file under a Baseline heading |
| **1. Scaffolding** ✓ | `Addon.lua` (113 lines) replaces AceAddon/AceEvent/AceConsole; dropped from `embeds.xml` and `.pkgmeta`; `tests/addon_spec.lua` added | Done. 271 tests green, 38,971 bytes gone, chat output byte-identical to AceConsole's |
| **2. Settings seam** ✓ | `Settings.lua` (145 lines): `Profile/Get/Set`, validation on read, and two-tier change notification; nine modules repointed; the `Options.lua` debounce retired | Done. 294 tests green; `Options.lua` touches `db.profile` only where it binds the seam |
| **3. Preview surface** ✓ | `Preview.lua` (151 lines) drives the pipeline's own paint and anchor functions against a replica frame | Done. 312 tests green; the spec covers three shield states × four anchor modes, including the native-visual-only branch |
| **4. Panel** | Widget kit, four pages, movable window; ship behind `/osr options2` beside the Ace panel for one release | Feature parity with the current schema, verified page by page |
| **5. Retire** | Delete `Options.lua`/`OptionsDropdowns.lua`, remove AceConfig/AceGUI/AceDBOptions; re-run §6 | 361 KB gone; measurements recorded next to the baseline |
| **6. Diagnostics** | Tier 0 `/osr report`; Tier 1 flag; port the window to the new kit | `/osr report` output pasteable into a GitHub issue |

Phases 1 and 2 are worth doing **whether or not the panel ever gets built**. Phase 1 deletes
a library with no call sites. Phase 2 gives the pipeline one place to read settings from,
which is good design under any UI. If this plan stalls after Phase 2, the codebase is
strictly better than it is today.

Phase 3 before Phase 4 is deliberate: the preview is the reason for the rewrite, it is the
part most likely to reveal that a paint function needs an argument it does not have, and it
is testable without a single widget existing.

---

## 10. Risks

- **Taint.** The panel is insecure code. It must never call a protected API, and nothing on
  it may run during combat lockdown. The existing `hooksecurefunc` taint is unrelated and
  unchanged.
- **The reload popup.** `OVERSHIELDSREFORGED_RELOAD_ANCHOR` recommends a reload on every
  anchor change. Before the new panel ships, find out whether that is still necessary —
  `BarLifecycle` restores native visuals and `_anchorMode` already forces repositioning, so
  it may be stale caution. Deleting it is a real UX win and belongs in Phase 4.
- **Testability.** AceGUI code is untestable today and `Debug.lua` has no widget specs, so
  this is not a regression — but it is an opportunity to do better. Keep page *definitions*
  as plain data (which rows exist, what each getter and setter does, what validates) in
  modules the suite can load, and keep the frame-building layer thin enough to be boring.
  `tests/support/mock_frame.lua` will need extending; that cost is real and belongs in the
  Phase 4 estimate.
- **`.pkgmeta`.** This file is added to the ignore list alongside `REFACTOR_PLAN.md` so it
  does not ship to users.
- **Interface churn.** `Settings.RegisterCanvasLayoutCategory` is the only Blizzard UI API
  the plan depends on, and only for the one-button Esc-path entry. If it changes, the slash
  command still works.

---

## 11. Open questions

These change the plan's shape, and are the maintainer's call rather than assumptions worth
burying in an estimate:

1. **Apply model.** Settings currently apply live. Keep that (with per-group Reset and a
   session-scoped Undo), or move to explicit Apply/Revert? Live + preview is recommended —
   the preview makes Apply/Revert mostly redundant.
2. **AceDB.** §5 recommends keeping it. If owning the SavedVariables format outright matters
   for release engineering or for a zero-dependency claim, that is a legitimate reason to
   overrule the matrix, and it is cheapest to do during Phase 2 while the seam is being
   built.
3. **Diagnostics in release.** §8 recommends tiered and shipped. The alternative — keep
   everything alpha-stripped — is defensible if "zero cost, no exceptions" outranks
   supportability.
4. **Broker.** Expose a LibDataBroker object for users who run a broker display, or no
   launcher at all beyond the slash command?
