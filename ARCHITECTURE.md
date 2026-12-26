# Architecture

How the addon works, and what to keep in mind when changing it.

## Files

In the order of the TOC:

| File | What it does |
|---|---|
| `Locales/enUS.lua` | All text that players see |
| `Core/Defaults.lua` | The default settings |
| `Shields/Textures.lua` | The bars, patterns, glows, positions and blend modes to choose from |
| `Shields/Amount.lua` | The shield amount as a number |
| `Core/Settings.lua` | Saved settings and profiles |
| `Core/SettingsImport.lua` | Settings from before the folder was renamed |
| `Shields/ShieldBar.lua` | Draws the shield on one frame |
| `Shields/Frames.lua` | Decides which of Blizzard's frames get a shield |
| `UI/Looks.lua` | The window's controls, in the Retail and the Camelot look |
| `UI/Preview.lua` | The example frames in the window |
| `UI/Menus.lua` | The window's menus and questions |
| `UI/Window.lua` | The options window |
| `UI/GameOptions.lua` | The page in the game's options |
| `Core/Addon.lua` | Startup and slash commands |

All files share the table `ns`. The addon has no libraries. If another addon provides LibSharedMedia, its textures are offered as well.

## How a shield is drawn

Blizzard updates the shields of a frame in `CompactUnitFrame_UpdateHealPrediction`, at most once per frame and screen update. `Frames.lua` hooks this function, so the addon needs no `OnUpdate` and no queue. It does nothing while no shield changes.

1. If the frame is a raid, group or pet frame that the player wants shields on, Blizzard's own shield is made transparent. Nothing else about it is changed.
2. Blizzard's shield still tells what to draw. If its glow is shown, the unit has an overshield. If only its bar is shown, the unit has a shield.
3. `ShieldBar.lua` draws the shield with the addon's own textures.

When the player turns a kind of frame off, Blizzard's shield becomes visible again.

## Rules

**Health and shields can be secret.** In group content, the game doesn't let addons calculate with them or compare them. They can only be passed on to a status bar or a text. That is why each position in `ShieldBar.lua` covers a part of the frame that already has the right size:

| Position | Covers | Maximum of the bar |
|---|---|---|
| After Health | Blizzard's own shield | always full |
| Over Health | the filled part of the health bar | current health |
| From the Left, From the Right | the whole health bar | maximum health |

**The preview isn't a copy.** It uses `ShieldBar.lua` as well, so it can't differ from the game.

**The keys of the settings stay as they are.** They come from older versions. Renaming one would reset it for everybody.

**The window is created when it is opened.** Until then, it needs no memory apart from its code.

**`OldSettings` ships under the old folder name.** The folder used to be called `Overshields_Reforged`. The game names the settings file after the folder and only reads it if that folder is installed. A release therefore includes a second, empty addon with the old name, which `Core/SettingsImport.lua` loads once. Both TOCs need the same `Interface` and `SavedVariables`. After a few releases, both can be removed. Players who update later than that start with the default settings.

## Tests

```sh
lua tests/run_tests.lua
```

They run the real files in a simulated client. See `tests/README.md`.
