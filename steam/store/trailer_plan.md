# Trailer plan (60 to 75 seconds, 1920x1080, 60 fps)

Steam autoplays the first trailer muted on the store page, so the first 5 seconds must work without sound and show gameplay, not logos. Captions carry the jokes.

| Time | Shot | Caption / audio |
|---|---|---|
| 0:00 to 0:04 | Photo-mode wide of the ship under way, then smash cut into the six-pane split screen as a rock looms out of the fog in the helm's view. CRUNCH, every pane shakes. | "ONE SHIP." |
| 0:04 to 0:08 | Zoom into the lookout's pane up in the crow's nest (range and bearing readout), then the helm's pane: a sail, fog, turning too late. | "EIGHT FRIENDS." |
| 0:08 to 0:12 | First-person sprint down the deck toward a geysering leak, crewmates running past. | "NOBODY SEES THE WHOLE PICTURE." |
| 0:12 to 0:20 | Split callouts: SAILS gauge (only visible to the sails player), PUMP gauge, LOOKOUT view. | "Every station hides its gauge. So... shout." |
| 0:20 to 0:28 | Kraken bubbles, tentacles slam the deck, cannons charge and fire. | Shanty kicks in. |
| 0:28 to 0:34 | The parrot lands on a head, controls flip, "STEER INTO THE ROCK! TRUST ME!" | |
| 0:34 to 0:40 | Storm and lightning, a fire spreads, someone douses it. | |
| 0:40 to 0:44 | Frozen North: a sailor slides helplessly across the iced deck past the pump. | "Walking is optional." |
| 0:44 to 0:54 | Mutiny Mode: secret orders screen, a helm gets jammed, "ACCUSED x3" stacks up over a sailor's head, they walk the plank and their pane cuts to bobbing in the wake. "...and was loyal. Oops." | "One of you is lying." |
| 0:54 to 0:58 | Results screen with crew awards. | |
| 0:58 to 1:05 | Logo over key art. "1 to 8 players. Local and Remote Play Together." Wishlist call to action. | |

**Capture tips:** record with OBS at 1920x1080 60 fps with real players shouting (keep their audio low in the mix; it sells the premise). `tests/store_shots.gd` shows how to stage exact situations if a shot is hard to get live, and `world.cinema = true` (photo mode) gives a single free camera for wide shots. Keep the HUD on; prompts help viewers read what's happening.
