# Hull of a Time

**One rickety ship. Two to eight sailors. One station each. Nobody sees the whole picture.**

Hull of a Time is a local couch party game about a crew that can only survive by yelling at each other. Every player runs one job on a leaky, overloaded ship, and every job only shows the information *that* job needs. The lookout can see the rocks but can't steer. The helmsman can steer but can't see. The sail handler is the only one who can read the wind. Storms, a grumpy kraken and one very drunk parrot do the rest.

Turn on **Mutiny Mode** and one of your friends is secretly trying to sink the ship.

**[▶ Play it in your browser](https://chiku524.github.io/ship-happens/)** (keyboard or gamepads, local multiplayer on one screen) · Windows, Linux and macOS builds are attached to every [CI run](https://github.com/chiku524/ship-happens/actions) and to tagged [releases](https://github.com/chiku524/ship-happens/releases).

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
| **Helm** | Steer the ship up and down to dodge rocks | Nothing ahead. You need the lookout |
| **Lookout** | Clear the fog, call out rocks and kraken bubbles | Rocks beyond the horizon, with distance, and the kraken's bubbles |
| **Sails** | Trim the sails to match the wind for speed | The wind gauge |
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
- **Everyone** shows the same "holding SPECIAL" ring, so holding the button proves nothing.
- **Accuse:** tap SPECIAL next to a crewmate to point at them. Accusations are public (skulls over heads). When a majority of the other living sailors accuse the same person, that sailor **walks the plank** and their role is revealed.
- **Crew wins** by reaching port or throwing every traitor overboard. **Traitors win** if the ship sinks or the loyal crew is outnumbered. Throw an innocent overboard and you're one pair of hands short for the rest of the trip.

![Mutiny Mode](docs/mutiny.png)

## Controls

Up to 8 players: 4 keyboard layouts plus any number of gamepads. Join from the lobby by pressing your ACT button.

| Player slot | Move | ACT | SPECIAL |
|---|---|---|---|
| Keyboard A | W A S D | E | Q |
| Keyboard B | I J K L | O | U |
| Keyboard C | Arrow keys | `.` | `/` |
| Keyboard D | Numpad 8 4 5 6 | Numpad 9 | Numpad 7 |
| Gamepad | Left stick / D-pad | A (Cross) | B or X |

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

- **Button prompts that teach as you play.** Walk up to anything useful and a prompt appears under your sailor using *your own* key, e.g. `E: take HELM`, `hold O: patch`, `A: shoo parrot`. Taking a station briefly shows how to leave it.
- **An original sea shanty.** A squeezebox, bass and foot-stomp shanty (written for this game, synthesized at startup) plays throughout and speeds up as the hull floods.
- **Three seas.** *Calm Seas* (gentler hazards, shorter trip) for first-timers, *Choppy* (the intended chaos) and *Hurricane* (relentless, longer trip).
- **Settings that stick.** Master and music volume, screen shake, film effects and fullscreen, saved between sessions.
- **Readable Mutiny.** Accusations are drawn as dashed arrows from accuser to suspect, so everyone can see the vote forming.
- **Sail again.** One button restarts with the same crew and mode.
- **Hazards ramp up.** The closer you get to port, the more often rocks and events hit, and bigger crews face a busier sea.
- **Training voyage.** The first time a crew presses Start, they get a two-minute guided tour instead of a real voyage. It goes one thing at a time (walking, the helm, leaks, the pump, sails, the fog and lookout, cannons, fire, the parrot, Mutiny accusations), points at what to do, uses each player's own buttons, and only moves on once someone has done it. Nothing can sink you while you learn. It can be skipped from the pause menu and replayed from settings.
- **First-voyage tips.** Crews who skip training still get a few tips on their first voyage of the session.
- **Crew awards.** Every voyage ends with tongue-in-cheek awards for the standouts: *Duct Tape Legend* (most leaks patched), *Bilge Rat* (most pump strokes), *Kraken's Nightmare*, *Professional Shover*, *Iron Grip*, *Eagle Eye*, *Favorite Perch* (wore the parrot longest) and, in Mutiny, *Master Saboteur*.

![Training voyage](docs/training.png)

![Crew awards](docs/end.png)

![Settings](docs/settings.png)

## Art direction: semi-realistic toy diorama

The look is a top-down "tabletop diorama": real-world materials and lighting, slightly exaggerated proportions so it still reads as a party game. **Every pixel is generated procedurally**, with no sprites, textures or audio files, so the whole game is original.

| Layer | How it's made |
|---|---|
| **Ocean** (`shaders/ocean.gdshader`) | Layered fbm swell with lit normals, sun glints, crest foam, foam hugging the hull, a bow wave, a wake that grows with speed, and the ship's soft shadow on the water. Storms darken and roughen it. |
| **Deck and hull** (`shaders/wood.gdshader`) | Procedural planking: per-plank tone, grain, growth rings, seams, butt joints, nails, ambient occlusion at the rails, and wet planks that darken and shine as water rises. |
| **Fog** (`shaders/fog.gdshader`) | Rolling noise fog that thins when someone is on lookout. |
| **Grade** (`shaders/post.gdshader`) | Soft bloom, filmic contrast, teal/orange split-tone, storm desaturation, lightning flashes, a red danger pulse when the ship is nearly sunk, vignette and film grain. |
| **Everything else** (`scripts/view.gd`) | Shaded sailors (skin tones, shirts, bandanas, swinging arms), faceted wet rocks with surf, a kraken with suckers and wet highlights, iron cannons on wooden carriages, a brass-hubbed helm, a canvas sail that bellies with speed, splintered leaks welling water, smoke and fireballs, and rain. Light comes from the upper left, with soft drop shadows on everything. |
| **Sound** (`scripts/sfx.gd`) | Every sound is synthesized at startup: cannon booms, hull crunches, splashes, pump squeaks, hammer taps, parrot squawks, rogue waves, thunder, the ship's bell and creaks, plus a looping sea ambience and storm wind. |

![Storm](docs/storm.png)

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
A headless simulation plays a full round with bots: it joins 4 players, runs the Mutiny role reveal, trims the sails, patches a leak, summons the kraken and shoots it off with the cannon, triggers the parrot and a storm, votes the traitor overboard, checks crew awards, pausing, difficulty, button prompts, dousing a deck fire and sliding on the Frozen North's ice, then checks both the "reach port" and "sink" endings.

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/sim_test.gd
# -> ALL SIM CHECKS PASSED
```

`tests/screenshots.gd` regenerates the images in `docs/` (needs a display, e.g. `xvfb-run`).

## Project layout

```
project.godot        Godot 4.5 project (GL Compatibility renderer, runs on low-end PCs and Steam Deck)
scenes/main.tscn     Single scene; everything is built in code
scripts/game.gd      Game logic: input, stations, hazards, mutiny rules, awards
scripts/view.gd      Rendering: layered scene, procedural art, HUD
scripts/sfx.gd       Procedural sound synthesis
shaders/             Ocean, wood, fog and post-process shaders
tests/sim_test.gd    Headless bot playthrough
scripts/tour.gd      Training voyage: the guided first-time tutorial
scripts/platform.gd  Steam layer: achievements, stats, rich presence, Remote Play (works without Steam)
tests/screenshots.gd Staged screenshots for this README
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
- [x] Semi-realistic art pass: shader ocean, procedural wood, lighting, grade
- [x] Procedural sound effects and ambience, gamepad rumble
- [x] Pause, difficulty ramp, first-voyage tips, crew awards

**Next**
- [x] Original sea-shanty soundtrack that speeds up as water rises
- [x] Contextual button prompts, difficulty select, saved settings, sail-again
- [x] Lightning and deck fires; Frozen North route
- [x] Web build on GitHub Pages; Windows, Linux and macOS exports via CI
- [ ] Sailor customization (hats, beards, coats) and idle/working animations
- [ ] More stations: anchor, crow's-nest spyglass, galley (feed the crew or they slow down), map table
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
