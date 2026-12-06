# Steam launch checklist

Steps marked **YOU** need your own Steamworks account, money, or legal identity, so only you can do them. Everything else is already in this repo.

## 0. Name (before anything public)

- [ ] **YOU:** pick the final name. Steam already has a game called "Ship Happens" (Daygames, 2019). Check the candidate on the Steam store, itch.io and a trademark search.
- [ ] Set `game/title` in Project Settings, then regenerate art: `python3 tools/make_store_assets.py --title "New Name"`.
- [ ] Search-replace the old title in `README.md` and `steam/store/store_page.md`.

## 1. Steamworks account (about 1 to 3 days)

- [ ] **YOU:** sign up at [partner.steamgames.com](https://partner.steamgames.com) and accept the Steam Distribution Agreement.
- [ ] **YOU:** enter bank details and complete the tax interview, plus identity verification.
- [ ] **YOU:** pay the **Steam Direct fee: US$100 per game**. It's recoupable once the game earns $1,000 adjusted gross revenue.
- [ ] **YOU:** create the app. Note the **App ID** and the depot IDs (App Admin > SteamPipe > Depots). Create three depots: Windows, Linux and macOS.

## 2. Wire in your App ID (about 10 minutes)

- [ ] Set `steam/app_id` in `project.godot` (currently `480`, Valve's public test app).
- [ ] `cp steam/steam.env.example steam/steam.env` and fill in the App ID and depot IDs. The file is git-ignored.
- [ ] Install GodotSteam: `tools/install_godotsteam.sh`. The game runs without it, but achievements, rich presence and the Remote Play invite need it.
- [ ] For local testing with Steam running, put your App ID in a `steam_appid.txt` next to the executable (git-ignored, never ship it).

## 3. Steamworks configuration

- [ ] **Achievements:** create the 14 from [`steam/achievements.md`](steam/achievements.md) with the same API names, and upload the icons.
- [ ] **Rich presence:** upload [`steam/rich_presence/english.vdf`](steam/rich_presence/english.vdf) (Community > Rich Presence Localization).
- [ ] **Remote Play Together:** tick it under App Admin > Remote Play. Guests join as extra controllers; with Valve's "allow keyboard" option they can use the keyboard too.
- [ ] **Steam Input:** set the default controller configuration to "Gamepad" (the game uses standard Xbox-style buttons).
- [ ] **Launch options:** Windows `ShipHappens.exe`; Linux `ShipHappens.x86_64` using the Steam Linux Runtime 3.0 (sniper); macOS `Ship Happens.app`.
- [ ] **Cloud saves (optional):** Steam Auto-Cloud with root `WinAppDataRoaming` / `MacAppSupport` / `LinuxXdgDataHome`, path `Godot/app_userdata/Ship Happens`, pattern `*.cfg`.

## 4. Store page (submit at least 7 business days before you want it live)

- [ ] Fill Store Presence using [`steam/store/store_page.md`](steam/store/store_page.md): short description, About This Game, tags, features, content survey and system requirements.
- [ ] Upload capsules, library art and screenshots from `steam/store/`.
- [ ] Record the trailer following [`steam/store/trailer_plan.md`](steam/store/trailer_plan.md). Recommended, not required.
- [ ] **YOU:** submit the store page for review. When it's approved, publish it as **Coming Soon**. Valve requires the Coming Soon page to be live for **at least two weeks** before release, and that's when wishlists build.

## 5. Builds

Either path works:

- **Locally:** export the builds (see README), then `STEAM_USERNAME=builder tools/steam_upload.sh "v1.0"`. Use a Steam account that only has build permissions.
- **From GitHub Actions:** add the repository variable `STEAM_APP_ID` and the secrets `STEAM_USERNAME` and `STEAM_CONFIG_VDF` (see the game-ci/steam-deploy docs for making the config.vdf). Pushing a `v*` tag builds with GodotSteam and uploads to the `beta` branch. The action assumes depot IDs are App ID +1 (Windows), +2 (Linux) and +3 (macOS), which is what Steamworks gives you when you create the depots in that order.
- [ ] Set the build live on the default branch in Steamworks > SteamPipe > Builds.
- [ ] **YOU:** submit the build for review. Valve plays it and checks the store page matches. Allow a few business days.

## 6. Steam Deck

- [ ] Test on a Deck (or Big Picture mode). The game already supports controller-only play everywhere: join, mode, seas, route, settings, achievements, Remote Play invite and Quit are all reachable on a gamepad. It goes fullscreen automatically on Deck and pauses if a controller disconnects mid-voyage.
- [ ] Request Deck compatibility review in Steamworks once the build is live.

## 7. Launch

- [ ] Pick a date at least two weeks after Coming Soon went live (more is better for wishlists).
- [ ] Optional: enter **Steam Next Fest** with a demo (one Home Waters voyage). Next Fest requires a demo build and registration ahead of the event.
- [ ] **YOU:** press Release.

## What's already done in this repo

- GodotSteam integration (`scripts/platform.gd`) that's off when Steam isn't there, so the same build runs on Steam, itch.io and the web
- 14 achievements with a local fallback, in-game toasts and an achievements screen; icons included
- Rich presence tokens and the Remote Play Together invite button (Settings menu)
- Steam Deck readiness: controller-only menus, Quit option, auto-fullscreen, pause on controller disconnect
- Export presets for Windows, Linux, macOS and Web; SteamPipe depot scripts and `tools/steam_upload.sh`; optional CI upload on tags
- Store kit: every required capsule, library asset and 1080p screenshot rendered from the real game, plus copy, tags and a trailer shot list
