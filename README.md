# Overshields Reforged

![Overshields Reforged logo: a shield inside a larger shield, split and welded by a bolt-shaped seam.](https://raw.githubusercontent.com/creed-us/OvershieldsReforged/main/docs/logo-with-name.png)

Blizzard's raid and group frames stop showing how large a shield is once a player is near full health. Overshields Reforged always shows it, even at full health, and lets you choose how shields look.

![The options window of Overshields Reforged.](https://raw.githubusercontent.com/creed-us/OvershieldsReforged/main/Overshields.png)

## Features

- Shows the full size of shields on Blizzard's raid frames and raid-style group frames, and on pet frames if you want.
- Separate looks for shields and overshields, or the same look for both. An overshield is a shield that is larger than the missing health.
- Choose the color, transparency, bar, pattern and glow, and where the shield is drawn: after health, over health, or from either side of the frame.
- A preview shows every change right away.
- Optionally shows the shield amount as a number, short (58K) or in full, wherever you want it on the frame.
- Profiles that you can share between characters.
- Two window looks: Retail, and Camelot, inspired by World of Warcraft: Forever.

## How to Use

Type **/osr**, or press **Esc** and go to **Options → AddOns → Overshields Reforged**.

The gear in the window has the look, size and position of the window, and blending options for shields.

**/osr reset** deletes all profiles and starts over with the default settings.

## Installation

Install it from [CurseForge](https://www.curseforge.com/wow/addons/overshieldsreforged) with an addon manager, or download the [latest release](https://github.com/creed-us/OvershieldsReforged/releases/latest) and extract it to your AddOns folder.

No other addons are needed. For more textures, install [SharedMedia](https://www.curseforge.com/wow/addons/sharedmedia) or another addon that comes with LibSharedMedia. Its textures are then listed along with the others.

## FAQ

### Why don't I see any shields?

The game only shows shields if **Display Incoming Heals** is turned on. Press **Esc**, go to **Options → Interface → Raid Frames** and check it. You can also type:

```
/console raidFramesDisplayIncomingHeals 1
```

In a group of five, the addon needs raid-style frames. Turn on **Use Raid-Style Party Frames** in Edit Mode.

### Does it work with other unit frame addons?

No. It only changes Blizzard's own frames. Addons like Cell, HealBot and VuhDo draw their own frames and have their own options for shields.

## License

Overshields Reforged is released under the [MIT License](https://github.com/creed-us/OvershieldsReforged/blob/main/LICENSE).
