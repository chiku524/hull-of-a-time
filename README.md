# Ship Happens

**One rickety ship. Two to eight sailors. One station each. Nobody sees the whole picture.**

Ship Happens is a local couch party game about a crew that can only survive by yelling at each other. Every player runs one job on a leaky, overloaded ship, and every job only shows the information *that* job needs. The lookout can see the rocks but can't steer. The helmsman can steer but can't see. The sail handler is the only one who can read the wind. Storms, a grumpy kraken and one very drunk parrot do the rest.

Turn on **Mutiny Mode** and one of your friends is secretly trying to sink the ship.

![Voyage in progress](docs/voyage.png)

---

## The pitch

Most co-op party games give everyone the same screen of information and test how fast you can react. Ship Happens splits the information instead. The game is played as much out loud as on the controller:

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
- **Water.** Every open leak fills the ship. At 100% you sink.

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
- **Lobby:** `Tab` / Select switches mode, `Space` / `Enter` / Start sets sail. `Esc` returns to the lobby.

Keys are bound by physical position, so the layouts work on AZERTY and other keyboards too.

## Running it

1. Install [Godot 4.5](https://godotengine.org/download) (standard build, no C# needed).
2. Clone this repo and open `project.godot` in Godot, or run it straight from a terminal:
   ```sh
   godot --path .
   ```
3. Press E, O, `.` or a gamepad's A button to join, then Space to set sail.

### Tests
A headless simulation plays a full round with bots: it joins 4 players, runs the Mutiny role reveal, trims the sails, patches a leak, summons the kraken and shoots it off with the cannon, triggers the parrot and a storm, votes the traitor overboard, then checks both the "reach port" and "sink" endings.

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/sim_test.gd
# -> ALL SIM CHECKS PASSED
```

`tests/screenshots.gd` regenerates the images in `docs/` (needs a display, e.g. `xvfb-run`).

## Project layout

```
project.godot        Godot 4.5 project (GL Compatibility renderer, runs on low-end PCs and Steam Deck)
scenes/main.tscn     Single scene; everything is built in code
scripts/game.gd      The whole prototype: input, stations, hazards, mutiny rules, drawing
tests/sim_test.gd    Headless bot playthrough
tests/screenshots.gd Staged screenshots for this README
docs/                Screenshots
```

Every visual in the prototype (ship, sea, sailors, kraken, parrot, fog, rain) is drawn procedurally with Godot's `_draw()` API. There are no third-party or borrowed assets in this repo; it's original from the first line.

## Why Godot 4

Free and open source (MIT), no royalties, exports to Windows, macOS, Linux and Steam Deck, and the [GodotSteam](https://godotsteam.com/) extension covers the Steamworks features this game needs. GDScript also makes it fast to iterate during a hackathon.

## Roadmap

**Hackathon build (now)**
- [x] Lobby with drop-in join for up to 8 local players (keyboard + gamepads)
- [x] Six stations with station-only information
- [x] Rocks, reefs, storms, kraken, drunk parrot
- [x] Mutiny Mode: secret roles, sabotage, public accusations, walk the plank
- [x] Headless bot test

**Next**
- [ ] Sound: creaking hull, cannon booms, a parrot with a voice, a sea-shanty soundtrack that speeds up as water rises
- [ ] Hand-drawn art pass and sailor customization (hats, beards, peg legs)
- [ ] More stations: anchor, crow's-nest spyglass, galley (feed the crew or they slow down), map table
- [ ] Split-information "mini-screens" per player on phones (Jackbox-style companion page) for true hidden roles
- [ ] Multiple voyages with different seas: icy north (slippery deck), ghost waters (stations swap places), tropical (the parrot has friends)
- [ ] More Mutiny roles: the Quartermaster (sees one traitor action per voyage), the Stowaway (wins if never accused)

**Steam release**
- [ ] Steam Remote Play Together support, so friends can join a local session online
- [ ] Steamworks achievements and rich presence via GodotSteam
- [ ] Steam Input glyphs and Steam Deck verification
- [ ] Store page, trailer, and a demo for Steam Next Fest

## License

MIT, see [LICENSE](LICENSE).
