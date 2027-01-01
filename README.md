# BeepBoop Macro

A free macro for Roblox Anime Adventures. It starts your matches from the lobby, places and upgrades your units, picks cards, then plays again. It handles Dungeons, Legend Stages, Infinites, Raids, Infinity Castle, Misty, Heaven's Stadium (Survival too), the Summer Event, Portals and Artifacts.

[Download the latest version](https://github.com/KeroBeepBoop/BeepBoop-Macro/releases/latest) | [Join the Discord](https://discord.gg/9Qub28VHY3)

## What you need

- Windows, with the display scale at 100% (Windows Settings > System > Display)
- [AutoHotkey v2](https://www.autohotkey.com/). Version 1 does not work.
- Roblox in a window. Full screen does not work.
- Room for the macro window, which is 1266 x 692 pixels

## Install

1. Install AutoHotkey v2.
2. Open the [latest version](https://github.com/KeroBeepBoop/BeepBoop-Macro/releases/latest) and download the `BeepBoop.macro` zip under "Assets".
3. Extract the whole zip into a folder. The macro can't run from inside the zip.
4. Double-click `Macro.ahk`.

## Before the first start

Set these in the Anime Adventures settings:

| Setting | Value |
|---|---|
| Disable Auto-Open Upgrade UI | OFF |
| Show Upgrade UI on Left | ON |
| UI layout | Desktop |

In the Roblox settings, set Graphics Quality to 1 bar.

Then set up the macro:

1. Open Anime Adventures, stay in the lobby and don't turn the camera.
2. Press F1. Roblox is resized and lined up inside the macro window.
3. In the Main tab, choose what to play in "Target Activity".
4. In the Units tab, fill in your team (next section).
5. Press F2 to start.

Leave the mouse and keyboard alone while it plays, because the macro uses them. Every change you make in the tabs is saved by itself.

| Key | What it does |
|---|---|
| F1 | Align Roblox |
| F2 | Start |
| F3 | Stop |
| F4 | Pause |

You can change these keys in the System tab.

## Set up your units

Each row of the Units tab is one slot of your in-game team, in the same order. Tick the slots you use, then choose how many to place (Qty), the upgrade level to stop at (Max Upg) and the target.

Leave the role on Other for a normal unit. These units need their own role:

| Role | Use it for |
|---|---|
| Farm | Money units. The game's auto upgrade is turned on. |
| Auto | Any other unit you want the game to upgrade by itself |
| Fat | Big units that need more space around them |
| Hill | Units that only go on hills |
| Buffer | 4 of the same buff unit, such as Erwin, timed for an infinite buff. Set Qty to 4 and type your SPA curse at the bottom of the tab. |
| Rukia | 3 Rukia, timed for an infinite slow. Set Qty to 3. |
| Megumi | Picks the Mahoraga form and adaptations you chose in the tab |
| Megumin | Uses her ability once, at level 6 |
| Misty | Upgraded to level 2 as soon as he is placed |
| Enel | Uses Sky Ark |
| Vego and Carrot | One slot each. They are fused when both are maxed. Carrot goes on a hill. |
| Magician | Puts his gums on the path |
| Griffin | Placed alone, then fed with your Buffers until he is reborn |
| Chrollo | For Lucil. He steals the ability of the slot you choose in "Chrollo steals slot", on the same tab. |

"Farms far away" keeps your farms away from the other units. With "Use Priority Order", units are upgraded in the order you set below it.

## The other tabs

Activity shows the options of what you play: Find Match and Replay, dungeon shop and shrine choices, or where units go in Heaven's Stadium. For an infinite, you can also choose the wave to leave at. For Stadium Climb, "Buy upgrades with the tickets" buys the shop's upgrades after each floor. For Portals, choose which one to open and what to play when you have none left.

Maps sets the camera and the walk at the start of each map. Type a name in the search box to find a map. Sky Island can have one setup for each set of open paths, named by their colors on the minimap (R, G, B). Most people never need to touch it.

Cards is the order in which cards are picked. Drag a card to move it.

System has the Discord messages, the keys, the color theme, the picture tools and an option to run Roblox at 30 FPS to use less CPU (beta).

## The dungeon

The macro reads the map of each floor, then plays keys, treasures and coins first, cursed rooms just before the boss, and the shop last. Two things to set up:

- Units tab: write the names of your DPS, buffers, slows and farms, best first. The macro picks a team for each room from these lists. "Always use it" keeps a DPS in every room, unless the room bans it.
- Activity tab: sort the rooms and the treasures, and tick the curses you accept. For the shrines, choose which treasures are worth their curse.

At "Choose a Run", it always keeps the old run.

## Play as a party (beta)

The Party tab lets several players run the macro in the same matches.

- Host: choose Host and the number of players. The macro opens its own server, sends the invites, waits for everybody, then plays the activity of the Main tab. Its Server ID is sent to your Discord: give it to the guests.
- Guest: choose Guest and type the host's Server ID. The macro joins, accepts the invite and plays what the host starts.

## Presets

A preset keeps your activity, units, options and party role. The list is at the top right, and the `•••` button next to it lets you create, rename, export or import one. "Copy code" gives a short code to send to a friend. Your webhook is never in it.

"Playlist" in the Main tab plays several presets in a row.

## Discord messages

To get your results with a webhook:

1. In your Discord channel, open Edit Channel > Integrations > Webhooks, create one and copy its URL.
2. In the System tab, paste it in "Webhook URL".
3. Tick "Results & Alerts" and press Test.

You can also use your own Discord bot and control the macro from your phone with commands such as `!status`, `!screen`, `!start` and `!stop`. Open System > "Bot Setup & Auto Restart...", then "Setup Guide". It takes about 5 minutes.

Don't share your webhook URL, your bot token or the `Lib\Settings` folder. Both are saved in it.

## Several accounts at once

`Accounts.ahk` runs the macro on several Roblox accounts on the same PC. Each account gets its own Windows account and its own desktop, so your mouse stays free.

You need Remote Desktop turned on in Windows, and RDP Wrapper to open several desktops at once. The "Install RDP" button sets up both. RDP Wrapper is not made or supported by Microsoft. Windows Home should work too, but this is still in beta. Each account uses about 3 GB of memory.

1. Open `Accounts.ahk` and press "+ Add Account".
2. In the new desktop, sign in to Roblox and check your settings. You only do this once.
3. After that, press Start in the Accounts window.

## If something goes wrong

**"The lobby was not detected"**: go back to the lobby, rejoin if you turned the camera, and press F1. The message also tells you what it found, such as a display scale that is not 100%.

**The macro no longer recognises the game**, often after a Roblox or game update: open System > Image Tools and press "Check Detection". It tells you what to change.

**Something else**: press "Open Logs" in the Main tab and send the last file on [Discord](https://discord.gg/9Qub28VHY3), with a screenshot. Logs are kept for 7 days.

## Update

From v2.6 on, an "Update" button shows up in the title bar when a new version is out. One click installs it. Your settings, presets, webhook and recaptured images are kept.

From v2.5 or older, download the new version by hand one last time and extract it into a new folder. To keep your presets and settings, copy the `Lib\Settings` folder from the old version into the new one.

## Credits

Made by kero.exe (Discord: @kero.exe). If you use, change or share this code, credit @kero.exe and keep the notice at the top of `Macro.ahk`. FindText, Gdip_All and OCR belong to their own authors.
