# Hull of a Time

**One rickety ship. Two to eight sailors. One station each. Nobody sees the whole picture.**

Hull of a Time is a first-person couch party game about a crew that can only survive by yelling at each other. The screen splits into one pane per sailor, and each pane is that sailor's own eyes on the deck of a leaky, overloaded ship. Every player runs one job, and every job only shows the information *that* job needs. The lookout, up in the crow's nest above the fog, can see the rocks but can't steer. The helmsman can steer but can't see past the sail. The sail handler is the only one who can read the wind. Storms, a grumpy kraken and one very drunk parrot do the rest.

Turn on **Mutiny Mode** and one of your friends is secretly trying to sink the ship.

**[▶ Play it in your browser](https://chiku524.github.io/ship-happens/)** (keyboard or gamepads, split-screen multiplayer on one screen) · Windows, Linux and macOS builds are attached to every [CI run](https://github.com/chiku524/ship-happens/actions) and to tagged [releases](https://github.com/chiku524/ship-happens/releases).

[![CI](https://github.com/chiku524/ship-happens/actions/workflows/ci.yml/badge.svg)](https://github.com/chiku524/ship-happens/actions/workflows/ci.yml)

![Voyage in progress](docs/voyage.png)

---

## The pitch

Most co-op party games give everyone the same screen of information and test how fast you can react. Hull of a Time splits the information instead. The game is played as much out loud as on the controller:

> "ROCK, HIGH, TWENTY METRES!" "WHICH WAY IS HIGH?" "THE PARROT IS ON MY HEAD, I CAN'T STEER STRAIGHT!" "WHO IS DRILLING HOLES IN THE DECK?!"

The design rule is simple: **if a station has a gauge, only the person at that station can see it.** Everyone else has to be told.

## Modes

### Chaos Crew (co-op, 1–8 players)
Sail the ship from the harbor to port before the hull fills with water.

| Station | What you do | What only *you* can see |
|---|---|---|
| **Helm** | Steer the ship left and right to dodge rocks | A sail and a wall of fog. You need the lookout |
| **Lookout** | Climb to the crow's nest, scan the sea, call out rocks and kraken bubbles | Over the fog: rocks with range and bearing, and the kraken's shadow under the water |
| **Sails** | Trim the sails to match the wind for speed | The wind gauge (and a sail that bellies or flaps to match) |
| **Port / Starboard cannons** | Hold and release to fire at tentacles on your side | Your own charge meter |
| **Pump** | Mash to pump water out | The exact water level |
| **Anyone on deck** | Patch leaks, unjam stations, shoo the parrot | |

**Hazards**
- **Rocks and reefs** smash into the hull and open new leaks.
- **Storms** swing the wind wildly and send rogue waves that slide everyone across the deck.
- **The kraken** wraps tentacles around the ship, slows it down and punches holes in the deck until the cannons drive it off. Only the lookout sees it coming.
- **The drunk parrot** lands on someone's head, flips their controls and shouts terrible orders ("STEER INTO THE ROCK! TRUST ME!"). A crewmate has to come over and shoo it away. You can't shoo it off your own head.
- **Lightning and fire.** Storm lightning can set the deck alight. Fires grow, spread, scorch through the hull into new leaks and make nearby stations too hot to use. Hold ACT next to a fire to douse it. A flooded deck slowly puts fires out on its own, which is the only good thing about a flooded deck.
- **Water.** Every open leak fills the ship. At 100% you sink.

### Routes
Pick a route in the lobby with `F4` / Y.

- **Home Waters:** rocks, storms with lightning and deck fires, the kraken and the parrot.
- **Frozen North:** icebergs instead of rocks, a frosted sea full of drifting ice, blizzards instead of thunderstorms, and an iced deck where sailors build momentum and slide past where they meant to stop.

![Frozen North](docs/north.png)

### Mutiny Mode (social deduction, 3–8 players)
Same ship, same hazards, plus one secret traitor (two traitors with 6+ players).

- **Secret orders:** before the voyage, each player in turn holds ACT to peek at their role while everyone else looks away.
- **Traitors** hold SPECIAL for 2 seconds to sabotage: at a station it **jams** the station (crew must hold ACT on it to fix it); on open deck it **drills a new leak**. Sabotage has a 15 second cooldown.
- **Everyone's pane** shows the same "holding SPECIAL" ring, so holding the button proves nothing. Every pane is on the same screen, though, so a traitor has to pick a moment when nobody is watching theirs.
- **Accuse:** face a crewmate and tap SPECIAL to point at them. Accusations are public ("ACCUSED" floats over the suspect's head, skulls appear in their pane). When a majority of the other living sailors accuse the same person, that sailor **walks the plank** and their role is revealed.
- **Crew wins** by reaching port or throwing every traitor overboard. **Traitors win** if the ship sinks or the loyal crew is outnumbered. Throw an innocent overboard and you're one pair of hands short for the rest of the trip.

![Mutiny Mode](docs/mutiny.png)

## Controls

Up to 8 players: 4 keyboard layouts plus any number of gamepads. Join from the lobby by pressing your ACT button.

| Player slot | Walk | Turn / look | ACT | SPECIAL |
|---|---|---|---|---|
| Keyboard A | W / S | A / D | E | Q |
| Keyboard B | I / K | J / L | O | U |
| Keyboard C | Up / Down | Left / Right | `.` | `/` |
| Keyboard D | Numpad 8 / 5 | Numpad 4 / 6 | Numpad 9 | Numpad 7 |
| Gamepad | Left stick (walk and strafe) | Right stick | A (Cross) | B or X |

Everyone plays in first person. Keyboards have four keys each, so they turn on the spot and walk where they face, and the view glances down by itself when there is a leak or a fire at your feet. Gamepads walk and strafe on the left stick and look around freely with the right. At a station, left/right looks around (the lookout can scan almost the whole horizon), except at the helm where it steers.

**Split screen:** one pane per sailor. Two players stack top and bottom, three or four get a 2x2 grid, five or six get 3x2 and seven or eight get 4x2. With an odd crew the last sailor gets a wider pane instead of a blank one.

- **ACT:** grab a station, use the station (fire, pump), hold to patch a leak or unjam a station, shoo the parrot off someone else.
- **SPECIAL (tap):** leave your station. On open deck: **shove** a crewmate in Chaos Crew, **accuse** them in Mutiny Mode.
- **SPECIAL (hold 2s):** sabotage, if you're a traitor.
- **Lobby:** `Tab` / Select switches mode, `Space` / `Enter` / Start sets sail.
- **Lobby extras:** `F2` / LB cycles the seas (Calm, Choppy, Hurricane). `F4` / Y switches route (Home Waters, Frozen North). `F3` / RB opens settings. `F11` toggles fullscreen anywhere.
- **Pause:** `Space` / `Esc` / Start pauses the voyage. While paused, `Tab` / Select abandons ship back to the lobby and `F3` / RB opens settings.
- **After a voyage:** `Space` / Start sails again with the same crew; `Tab` / Select / `Esc` returns to the docks.
- **Rumble:** gamepads shake on rock hits, rogue waves, shoves and cannon fire.

Keys are bound by physical position, so the layouts work on AZERTY and other keyboards too.

## Party features

- **Button prompts that teach as you play.** Walk up to anything useful and a prompt appears in your pane using *your own* key, e.g. `E: take HELM`, `hold O: patch`, `A: shoo parrot`. Taking a station briefly shows how to leave it.
- **An original sea shanty.** A squeezebox, bass and foot-stomp shanty (written for this game, synthesized at startup) plays throughout and speeds up as the hull floods.
- **Three seas.** *Calm Seas* (gentler hazards, shorter trip) for first-timers, *Choppy* (the intended chaos) and *Hurricane* (relentless, longer trip).
- **Settings that stick.** Master and music volume, screen shake (also calms the ship's rolling), film effects, sun shadows and fullscreen, saved between sessions.
- **Readable Mutiny.** Accusations float over the suspect's head with a running count, so everyone can see the vote forming.
- **Overboard isn't the end.** A sailor who walks the plank keeps their pane: they bob in the wake watching the ship sail on, free to heckle.
- **Sail again.** One button restarts with the same crew and mode.
- **Hazards ramp up.** The closer you get to port, the more often rocks and events hit, and bigger crews face a busier sea.
- **Training voyage.** The first time a crew presses Start, they get a two-minute guided tour instead of a real voyage. It goes one thing at a time (walking, the helm, leaks, the pump, sails, the fog and lookout, cannons, fire, the parrot, Mutiny accusations), drops a golden arrow on what to do and tells each pane which way to turn to find it, uses each player's own buttons, and only moves on once someone has done it. Nothing can sink you while you learn. It can be skipped from the pause menu and replayed from settings.
- **First-voyage tips.** Crews who skip training still get a few tips on their first voyage of the session.
- **Crew awards.** Every voyage ends with tongue-in-cheek awards for the standouts: *Duct Tape Legend* (most leaks patched), *Bilge Rat* (most pump strokes), *Kraken's Nightmare*, *Professional Shover*, *Iron Grip*, *Eagle Eye*, *Favorite Perch* (wore the parrot longest) and, in Mutiny, *Master Saboteur*.

![Training voyage](docs/training.png)

![Crew awards](docs/end.png)

![Settings](docs/settings.png)

## Art direction: cartoon-realistic

Stylized shapes, realistic light. The eight sailors are chunky, big-headed and each a character of their own, the ship is a stubby tub with a patched sail, and the kraken is bubblegum pink. But everything is lit and shaded like the real thing: a low sun casting shadows across the planks, wet decks that shine, fresnel and glitter on the water, fog that genuinely hides the sea. **Every mesh, material and sound is generated in code**, with no models, textures or audio files, so the whole game is original.

| Piece | How it's made |
|---|---|
| **Sea** (`shaders/ocean3d.gdshader`) | Layered swell that really moves the surface, fine ripples in the normals, sky reflections and sun glitter, foam on crests, foam hugging the hull and a wake that grows with speed. Storms raise the swell and darken the water. |
| **Sky** (`shaders/sky.gdshader`) | A painted gradient, a warm sun and puffy clouds with lit tops and shaded bellies. Storms close the cloud cover, the Frozen North turns it pale and cold. The same sky lights the scene and reflects in the water. |
| **Deck and hull** (`shaders/wood3d.gdshader`) | Procedural planking in the ship's own space: per-plank tone, grain, seams, butt joints and nails, chipped teal paint, a gold rail, tar below the waterline, a wet sheen as the hull floods and frost in the north. |
| **Sail** (`shaders/sail.gdshader`) | Striped, patched canvas that bellies when the trim matches the wind and flaps when it doesn't, with sunlight glowing through it. |
| **Fog** | Depth fog per camera. On deck you see a ship's length; from the crow's nest you see three times as far. Kraken omens are drawn on a layer only the lookout's camera renders. |
| **Ship, crew and creatures** (`scripts/world3d.gd`) | A lofted hull with a rounded prow, masts, shrouds, a crow's nest, cannons that kick back, a brass-hubbed wheel, a working pump lever, barrels and crates you have to walk around. Eight sailors with their own silhouettes and swinging limbs (you never see your own body, only your shadow). Faceted sea stacks and icebergs, a kraken that surfaces alongside to watch its tentacles work, blinking under the dinghy it wears as a hat, a tipsy parrot with a thimble of grog, geysering leaks, fires that light the deck, rain, snow and a lighthouse island that slides out of the fog at the end. |
| **Grade** (`shaders/post.gdshader`) | Filmic tone mapping and glow in the 3D pass, then a light split-tone, storm desaturation, lightning flashes, a red danger pulse when the ship is nearly sunk, vignette and film grain. |
| **Sound** (`scripts/sfx.gd`) | Every sound is synthesized at startup: cannon booms, hull crunches, splashes, pump squeaks, hammer taps, parrot squawks, rogue waves, thunder, the ship's bell and creaks, plus a looping sea ambience and storm wind. |

![Storm](docs/storm.png)

### The crew

Each player slot is its own character, built from primitives in `scripts/crew.gd` and tinted with that player's color. They have different heights, so they also see the deck from different eye levels. They line up and wave in the lobby.

| Slot | Sailor | What you need to know |
|---|---|---|
| P1 | **Cap'n Bluster** | Self-appointed captain. Enormous tricorn, enormous moustache, modest competence. |
| P2 | **Deep-Sea Dot** | Lives inside a brass diving helmet. Nobody has seen the face. Two eyes at the porthole is all you get. |
| P3 | **Old Squall** | Sou'wester, oilskins, a beard with its own weather, and today's catch in the coat pocket. |
| P4 | **Fern** | Ship's botanist. Wears a planter as a backpack and has a sprout growing out of the hat. |
| P5 | **Granny Gale** | Tiny. Knitting needles through the bun, handbag on the arm. Shoves like anyone else. |
| P6 | **Maestro Wheeze** | All leg, a floppy feathered hat, a cape and a concertina. One shanty, forty verses. |
| P7 | **Definitely A Barrel** | A stowaway in a barrel, wearing the lid as a hat. Nobody has noticed. |
| P8 | **Cookie** | The galley is wherever Cookie is standing. Never puts the spoon down. |

![The crew](docs/crew_a.png)
![More of the crew](docs/crew_b.png)
![The kraken](docs/kraken.png)

## Running it

1. Install [Godot 4.5](https://godotengine.org/download) (standard build, no C# needed).
2. Clone this repo and open `project.godot` in Godot, or run it straight from a terminal:
   ```sh
   godot --path .
   ```
3. Press E, O, `.` or a gamepad's A button to join, then Space to set sail.

### Builds
`export_presets.cfg` has Web, Windows, Linux and macOS presets. With Godot's export templates installed:

```sh
mkdir -p build/web build/windows build/linux build/macos && touch build/.gdignore
godot --headless --path . --export-release Web       # also: Windows, Linux, macOS
```

GitHub Actions (`.github/workflows/ci.yml`) runs the bot playtest on every push, exports all four builds, deploys the web build to GitHub Pages, and attaches the builds to a GitHub Release whenever a `v*` tag is pushed.

### Tests
A headless simulation plays a full round with bots: it joins 4 players, runs the Mutiny role reveal, checks that every sailor gets their own pane, that turning and walking work in first person, that the lookout's camera is up the mast with the long view and that nobody renders their own body, then trims the sails, patches a leak, summons the kraken and shoots it off with the cannon, triggers the parrot and a storm, votes the traitor overboard, checks crew awards, pausing, difficulty, button prompts, dousing a deck fire and sliding on the Frozen North's ice, then checks both the "reach port" and "sink" endings.

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/sim_test.gd
# -> ALL SIM CHECKS PASSED
```

`tests/screenshots.gd` regenerates the images in `docs/` (needs a display, e.g. `xvfb-run`).

### How the first-person view is put together
The simulation in `game.gd` never left the flat deck plan it was born on: positions are 2D, a sailor has a heading and a pitch, and the whole thing runs headless for the bot test. `world3d.gd` reads that state every frame and poses the 3D ship around it, and gives each sailor a camera in their own pane. All panes look into the same world, so you can watch a crewmate walk past in your view while they watch you in theirs. `world.cinema = true` swaps the panes for one free camera, which is how the key art in `steam/store/` is shot.

## Project layout

```
project.godot        Godot 4.5 project (GL Compatibility renderer, runs on low-end PCs, Steam Deck and the web)
scenes/main.tscn     Single scene; everything is built in code
scripts/game.gd      Game logic on a flat deck plan: input, stations, hazards, mutiny rules, awards
scripts/crew.gd      The eight sailors, one design per player slot
scripts/world3d.gd   The 3D world: ship, sea, sky, crew, creatures, and the split-screen cameras
scripts/view.gd      HUD: per-pane overlays, shared banners, menus, end screens
scripts/sfx.gd       Procedural sound synthesis
shaders/             Sea, sky, wood, sail and post-process shaders
tests/sim_test.gd    Headless bot playthrough
scripts/tour.gd      Training voyage: the guided first-time tutorial
scripts/platform.gd  Steam layer: achievements, stats, rich presence, Remote Play (works without Steam)
tests/screenshots.gd Staged screenshots for this README
tests/crew_shots.gd  Close-ups of the crew and the kraken
tests/store_shots.gd Staged 1080p/4K shots for the Steam store
tools/               Store asset generator, GodotSteam installer, SteamPipe upload script
steam/               Store kit, achievement icons, SteamPipe scripts, rich presence tokens
docs/                Screenshots
```

There are no third-party or borrowed assets in this repo. Every visual and every sound is generated in code, so the game is original from the first line.

## Steam

The game is ready to go on Steam once the account steps are done. Start with [STEAM_LAUNCH.md](STEAM_LAUNCH.md), a step-by-step checklist that marks which steps only the owner can do (Steamworks signup, the app fee, tax and bank details, review submissions).

- **Achievements:** 14 of them, saved locally and synced to Steam when GodotSteam is installed. Press Start in the lobby, then pick Achievements. See [steam/achievements.md](steam/achievements.md).
- **Remote Play Together:** the game is local multiplayer, so friends join over Steam with no netcode. The settings menu has an Invite button that opens the Steam overlay.
- **Steam Deck:** GL Compatibility renderer, full controller support, runs fullscreen on Deck.
- **Store kit:** capsules, library art and screenshots rendered from the real game in [steam/store/](steam/store/), plus copy and tags in [store_page.md](steam/store/store_page.md) and a [trailer plan](steam/store/trailer_plan.md).
- **Uploads:** `tools/steam_upload.sh` for a manual upload, or push a `v*` tag and CI uploads to the beta branch.

## Why Godot 4

Free and open source (MIT), no royalties, exports to Windows, macOS, Linux and Steam Deck, and the [GodotSteam](https://godotsteam.com/) extension covers the Steamworks features this game needs. GDScript also makes it fast to iterate during a hackathon.

## Roadmap

**Hackathon build (now)**
- [x] Lobby with drop-in join for up to 8 local players (keyboard + gamepads)
- [x] Six stations with station-only information
- [x] Rocks, reefs, storms, kraken, drunk parrot
- [x] Mutiny Mode: secret roles, sabotage, public accusations, walk the plank
- [x] Headless bot test
- [x] First person in split screen for up to 8, with a cartoon-realistic 3D art pass: shader sea and sky, procedural wood, sun shadows, fog
- [x] Procedural sound effects and ambience, gamepad rumble
- [x] Eight unique crew characters, a kraken with a face
- [x] Pause, difficulty ramp, first-voyage tips, crew awards

**Next**
- [x] Original sea-shanty soundtrack that speeds up as water rises
- [x] Contextual button prompts, difficulty select, saved settings, sail-again
- [x] Lightning and deck fires; Frozen North route
- [x] Web build on GitHub Pages; Windows, Linux and macOS exports via CI
- [ ] Sailor customization (hats, beards, coats) and idle/working animations
- [ ] Mouse look for a solo keyboard player
- [ ] More stations: anchor, galley (feed the crew or they slow down), map table
- [ ] Split-information "mini-screens" per player on phones (Jackbox-style companion page) for true hidden roles
- [ ] More routes: ghost waters (stations swap places), tropical (the parrot has friends)
- [ ] More Mutiny roles: the Quartermaster (sees one traitor action per voyage), the Stowaway (wins if never accused)

**Steam release**
- [x] Steam Remote Play Together support, so friends can join a local session online
- [x] Steamworks achievements and rich presence via GodotSteam
- [x] Steam Deck readiness (controller-only play, fullscreen, low-end renderer)
- [x] Store page kit: capsules, library art, screenshots, copy, trailer plan
- [ ] Record the trailer and get Steam Deck Verified
- [ ] A demo for Steam Next Fest

## License

MIT, see [LICENSE](LICENSE).
