# Launch checklist: first free public test

No monetization yet (donations, game passes, etc. come later).

## 1. Test in Studio first
- [ ] **Solo:** Play, and play through at least one full building: smoke wave (crouch),
      fire wave (shelter + close the door), hot door (F), elevator trap, small fire
      (extinguisher), rescue pets until "ALL PETS RESCUED" and the next building appears.
- [ ] **Output window:** no red errors. Yellow `rbxasset://sounds/...` warnings mean a
      built-in sound is missing: swap that sound's id in `Config.Sounds`.
- [ ] **Several players:** Test tab → Clients and Servers → 2 or 3 players → Start.
      Check: everyone sees each other's carried pets, slide and crouch poses, doors and sounds;
      leaderboard (Tab) lists everyone; pets left counts down for all.
- [ ] **Phone:** Test tab → Device (emulator) → a phone. Check that the map, HUD, Crouch and
      Sprint buttons, the extinguisher button and menus all fit and work by touch.
- [ ] **Performance:** View → Stats / MicroProfiler (Ctrl+F6). If it lags, lower
      `Config.Themes.LampEvery` (fewer lamps), `Config.Flares.Count`, or `Config.Maze.Width/Depth`.

## 2. Studio settings (once, then save the place)
- [ ] Lighting → Technology = **Future**
- [ ] MaterialService → **Use2022Materials** = on
- [ ] Rojo connected and synced right before publishing (the code that runs is the code in
      the place file; `ServerScriptService.Server`, `ReplicatedStorage.Shared` and
      `ReplicatedStorage.Packages` must all be there).

## 3. Publish
- [ ] File → **Publish to Roblox** (create a new experience).
- [ ] Game Settings → **Security** → *Enable Studio Access to API Services* (saving +
      all-time leaderboard). Test that coins and pets are still there after rejoining.
- [ ] Game Settings → **Places** → max players per server (start with **12**: the building
      gets 20 + 4 pets per player, so more players means bigger rounds).
- [ ] Optional: Avatar settings, R15 recommended (the crouch pose bends knees on R15).

## 4. Creator Dashboard (create.roblox.com → your experience)
- [ ] **Name and description:** short and kid-friendly, mention that it teaches fire safety.
- [ ] **Icon**: ready at `docs/branding/icon.png` (512×512), upload it.
- [ ] **Thumbnails** (1920×1080): screenshots of the street, a wave, the map
      (in Studio: hide the HUD and press the screenshot button).
- [ ] **Experience Questionnaire / Content Maturity:** required before it can be public.
      Answer honestly (fire, no blood, no realistic violence; "caught" = carried out).
- [ ] **Audio:** only use sounds that are public or uploaded by you/Roblox (the defaults are
      built-in files, so they're fine).
- [ ] **Access:** first set to **Friends / private** and invite a few testers; then **Public**.

- [ ] Bump `Config.Version` for each new test build (shown on the loading screen and
      bottom-left), so testers can tell you which build they played.

## 5. During the test
- [ ] Watch **Analytics** in the Creator Dashboard: session length, retention, crashes.
- [ ] Ask testers: Is the first wave understandable? Too hard or too easy?
      Do they find shelters in time? Is the map helpful?
- [ ] Tune numbers in `src/shared/Config.luau`: wave speed (WaveTypes), calm time,
      shelters, pets per building, upgrade prices.

## Not tested yet (watch for these)
- Crouch/slide poses on unusual avatars (feet in the floor, knees bending wrong).
- Built-in sound files: some names may not exist in every Roblox version.
- Saving/all-time leaderboard: only works in the published game.
- Big servers: build time when a new building loads (a short hitch is normal).

## Later
- Donations / game passes / developer products, badges, daily quests, more themes.
