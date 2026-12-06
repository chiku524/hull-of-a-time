# Store page kit

Everything needed to fill in **Steamworks > Store Presence**. To rename, change `game/title` in Project Settings, re-run `tools/make_store_assets.py --title "New Name"`, and search-replace "Hull of a Time" below.

## Assets (all generated from real in-game renders)

Screenshots are the real six-player split screen. Capsules and library art are shot with the game's photo mode (one wide camera on the same scene), since a split screen makes poor key art.

| Steamworks slot | File | Size |
|---|---|---|
| Header capsule | `capsules/header_capsule_920x430.png` | 920x430 |
| Small capsule | `capsules/small_capsule_462x174.png` | 462x174 |
| Main capsule | `capsules/main_capsule_1232x706.png` | 1232x706 |
| Vertical capsule | `capsules/vertical_capsule_748x896.png` | 748x896 |
| Page background (optional) | `capsules/page_background_1438x810.png` | 1438x810 |
| Screenshots (5+ required) | `screenshots/01_kraken.png` ... `06_awards.png` | 1920x1080 |
| Library capsule | `library/library_capsule_600x900.png` | 600x900 |
| Library header | `library/library_header_920x430.png` | 920x430 |
| Library hero (no text) | `library/library_hero_3840x1240.png` | 3840x1240 |
| Library logo (transparent) | `library/library_logo_1280x720.png` | 1280x720 |
| Achievement icons | `../achievements/*.jpg` | 256x256 |

Mark screenshots 01 to 05 as suitable for all ages. Screenshot 06 shows the results screen; Valve allows menus only if they're a distinctive part of the game, so treat it as optional.

To regenerate after art changes:

```sh
xvfb-run -s "-screen 0 3840x2160x24" godot --resolution 3840x2160 --fixed-fps 30 --path . --script res://tests/store_shots.gd -- out=steam/store/raw/clean hud=0
xvfb-run -s "-screen 0 1920x1080x24" godot --resolution 1920x1080 --fixed-fps 30 --path . --script res://tests/store_shots.gd -- out=steam/store/raw/hud
python3 tools/make_store_assets.py --title "Hull of a Time"
```

## Short description (max 300 characters)

> One rickety ship. Up to eight friends in first-person split screen. Everyone runs one station and only sees through their own eyes, so the only way to stay afloat is to shout. Dodge rocks in the fog, blast the kraken, douse lightning fires, and find the traitor before they sink you.

## About this game

> **Shout or sink.**
>
> Hull of a Time is a chaotic first-person party game for 1 to 8 players on one screen. Everyone gets their own pane, their own pair of eyes on deck, and one job on a leaky ship: the helm, the lookout, the sails, two cannons and the bilge pump. Here's the catch: **every gauge is visible only to the sailor at that station.** The lookout, up in the crow's nest above the fog, can see the rocks but can't steer. The helmsman can steer but can't see past the sail. Only the sail handler can read the wind. Everyone else has to be told, loudly.
>
> **The sea fights back**
> - Rocks and icebergs loom out of the fog and punch holes in the hull
> - Storms swing the wind and send rogue waves sliding the crew across the deck
> - Lightning sets the deck on fire, and fire spreads
> - A kraken wraps the ship in tentacles until the cannons drive it off
> - A very drunk parrot lands on someone's head, scrambles their controls and shouts terrible advice
>
> **Mutiny Mode**
> One of your friends is secretly a traitor, jamming stations and drilling holes when nobody's looking. Accuse a suspect, and when the majority agrees, they walk the plank. Throw the wrong sailor overboard and you're one pair of hands short.
>
> **Features**
> - 1 to 8 local players in split screen: keyboard (four layouts on one keyboard) and any mix of gamepads
> - A cartoon-realistic look: eight oddball sailors (a diving-helmet deckhand, a stowaway in a barrel, a granny with a handbag) and a bubblegum kraken in a stolen dinghy hat under real sun, shadows, fog and glittering water
> - Play online with friends through **Steam Remote Play Together**
> - Two routes (Home Waters, Frozen North) and three seas (Calm, Choppy, Hurricane)
> - A two-minute training voyage for first-timers, plus button prompts that teach as you play
> - An original sea shanty that speeds up as the ship floods
> - End-of-voyage crew awards like *Bilge Rat* and *Favorite Perch*
> - 14 Steam achievements
> - Steam Deck friendly: full controller support, readable text at 1280x800

## Tags (Steamworks allows up to 20; most important first)

Local Multiplayer, Party Game, Co-op, Local Co-Op, Social Deduction, Pirates, Naval, Funny, Chaotic, Couch Co-Op, Family Friendly, Casual, First-Person, Split Screen, Atmospheric, Indie, Multiplayer, Action, PvP, Cartoony

## Categories / features to tick

- Single-player (works solo, it's just harder)
- Shared/Split Screen, Shared/Split Screen Co-op, Shared/Split Screen PvP
- Remote Play Together, Remote Play on TV
- Full controller support
- Steam Achievements
- Family Sharing

## Content survey

No violence beyond slapstick (shoving, cannon fire at a kraken), no blood, no gambling, no user-generated content, no in-game purchases, no data collection. Answers should give an "Everyone" style rating.

## System requirements

| | Minimum | Recommended |
|---|---|---|
| OS | Windows 10 64-bit / macOS 11 / Ubuntu 22.04 | same |
| CPU | Dual core 2 GHz | Quad core 3 GHz |
| Memory | 4 GB RAM | 8 GB RAM |
| Graphics | OpenGL 3.3 / any GPU from 2014 on | Any discrete GPU |
| Storage | 200 MB | 200 MB |
| Input | Keyboard for up to 4, plus gamepads for 8 | Gamepads |

## Pricing suggestion

US$7.99 to $9.99 fits small local-party games. Launch with a 10 to 15% discount, and consider a demo for Steam Next Fest (a single Home Waters voyage is a good demo slice).
