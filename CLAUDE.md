# CLAUDE.md: Fire Rescue Maze (Roblox)

Project context for Claude Code. Read this first.

## What this game is
A public Roblox game for kids and older players. Everyone plays the same role: a firefighter
cadet in a burning, procedurally generated maze-building. **Core loop:** run in, rescue trapped
pets (rarer = deeper, closer to the fire), carry them back to the fire station, and earn coins
to buy upgrades. Fire/smoke **waves** sweep from the fire core toward the station every
~30–40 s. Inspired by the "escape the wave" genre (Escape Tsunami for Brainrots), but the
**skill is real fire safety**:

| Threat | Correct reaction (= the lesson) |
|---|---|
| Smoke wave | Crouch (C). Smoke floats above 3.5 studs |
| Fire wave | Get in a SHELTER room and CLOSE the fire door |
| Hot doors | Feel the door (F) first; opening a hot door = caught |
| Elevator "shortcut" | Trap: stuck for 7 s. Never use elevators |
| Flare-ups | Extinguisher works only on SMALL fires |

Getting caught = no death on screen: "firefighters carry you out", you respawn at the
station and lose the pets you were carrying. Lessons unlock **Safety Cards** (good ones
also pay coins). The emergency number is localized per country.

**AI wave director** (`src/server/WaveDirector.luau`): it tracks the catch rate (skill) and
which element players keep failing (weakness). It picks harder/faster waves for skilled
players, easier/slower ones for struggling players, and gives extra *practice* waves of
the element players fail at. The first 2 waves on a server are a fixed tutorial.

## Status
- v0.2: full gameplay loop written, **NOT yet playtested in Studio.** There may be small
  runtime errors. First job: run it in Studio, read the Output window, fix the errors.
- Static pass done (no Studio): `luau-lsp analyze` with Roblox definitions reports 0 errors,
  StyLua clean, `rojo build` succeeds. Strict-mode note: literal-union string types
  (`"N" | "S"`) widen to `string` when iterating lists, so MazeService uses record types
  (`PerDir<T>`) and `Dir = string`. Clients fire `RequestSync` on start to get the current
  wave state + profile (a queued remote event only reaches its first listener).
- v0.3 visual overhaul (code-built, no uploaded assets): 4 themed buildings that rotate on
  every rebuild (Apartment, School, Hospital, Warehouse: `Themes.luau`), furniture props,
  wall lamps that flicker near the fire, green EXIT signs pointing to the way out, scorched
  walls near the fire core, a city street outside (fire truck with raised ladder, pet
  ambulance, PET TRIAGE drop-off pad, police tape, lamps, trees), a burning facade with
  smoking windows, a city skyline, per-theme lighting. New UI (gradients, outlines,
  animations), custom extinguisher hotbar, slide (C while running), carried pets above the
  head, and effects (rescue sparkles, deposit confetti, steam, camera shake, embers).
  Playtested once by the owner: runs.
- v0.4: minimap top-left (rounded square, ClipsDescendants; CanvasGroup circle masks are
  unreliable), click/M opens a full-screen map with legend; no pet dots on maps by request;
  HP bar = 100 - Exposure (Roblox health bar hidden). HUD: map top-left, banner + tips in the
  middle, HP + coin/income/backpack chips in a right column (Roblox player list hidden) (player-centred, M = zoom, wave band + off-map arrow + status
  pill; Roblox chat moved to bottom-right, menu buttons in a row under the map), 3D pet models per species (`PetModels.luau`, used by server, followers
  and the Pet Index viewports), pets bob/look around and follow their carrier, sprint with
  stamina bar (Shift, server-owned "Stamina"/"Sprinting" attributes; Shift Lock is off),
  slide pose visible to everyone (root Motor6D override, `SlidePose.luau`). NOT playtested.
- Walls 18 studs, doors 11 (camera room under the roof). Launch checklist: docs/LAUNCH_CHECKLIST.md
- v0.5: each building has a fixed pet set (Config.Pets: base + per player, no respawn; caught
  players' pets run back in); all rescued -> celebration + new building (WaveService), waves
  per building as a backup. Leaderboard (Tab / 🏆): this server (leaderstats Rescued, Fires,
  Survived, Cards) and all-time top 10 (OrderedDataStore "TopRescued_v1" -> ReplicatedStorage
  attribute JSON). Roof over the maze (Config.Maze.Roof, CastShadow off). NOT playtested.
- v0.6-test: custom loading screen (`src/first/LoadingScreen.client.luau` -> ReplicatedFirst),
  Config.Version shown there and bottom-left, game icon `docs/branding/icon.png`,
  how-to for content: `docs/ADDING_CONTENT.md`.
- Best visuals need two Studio settings (not scriptable): Lighting.Technology = Future,
  MaterialService.Use2022Materials = true.
- Walls/floors can still be swapped for real art via `ServerStorage.TileKit` overrides
  (`Floor`, `Wall`, `WallDoorway`; see MazeService `kitPiece`).
- Sounds: every event has a slot in `Config.Sounds` ({id, volume, speed}); played via
  `client/Sounds.luau` (flat or 3D). Defaults use built-in `rbxasset://sounds/...` files; the alarm
  falls back to beeps. `Alarm`, `FireAmbience`, `Siren` need Creator Store IDs.
- `docs/GAME_DESIGN.md` and `README.md` were updated briefly; they may need polish.

## Stack / workflow
Luau (`--!strict`), Rojo 7.7.1 (code in Git, place on Roblox), Wally (Signal, Trove), Rokit,
Selene, StyLua, VS Code + Luau LSP. Setup: `scripts/setup.ps1` or `scripts/setup.sh`, then
`rojo serve` and connect from the Studio Rojo plugin. To test: an empty Baseplate place,
press Play. Everything (maze, station, spawn) is built at runtime.

## Architecture
```
src/shared   (ReplicatedStorage.Shared)
  Config        all tuning numbers
  Types         WaveState, SafetyEventKind, ProfileSnapshot...
  Remotes       WaveState, SafetyTip, Notice, ProfileChanged, Effect | SetCrouch, SetSprint, Slide, BuyUpgrade, RequestSync
  PetModels     3D pet models per species, Silhouette()
  Themes        building themes: materials, colors, props, lighting mood
  WaveTypes     Smoke, Fire, HeavySmoke, Flashover
  Pets          pet defs + RollForDepth(depth 0..1)
  Upgrades      Speed, Carry, Mask, Extinguisher (+ cost/effect functions)
  SafetyLessons lesson cards + tips
src/server   (ServerScriptService.Server)
  Main.server     Init() all services in ORDER, then Start()
  PlayerState     per-player session state (knocked, frozenUntil, carrying)
  WaveDirector    adaptive AI director
  EmergencyNumbers
  MazeProps       furniture builders (Sofa, Desks, Bed, Crates...), Lamp, ExitSign
  Station         the street in front of the building + fire station + spawn
  City            burning facade, roof smoke, skyline
  Atmosphere      per-theme Lighting (Atmosphere, Bloom, SunRays, ColorCorrection)
  Services/
    DataService        DataStore profile: coins, upgrades, pets, lessons, rescued; income tick
    SafetyEventService Record(player, kind): unlock card, bonus, tip; Recorded signal
    MazeService        generate (backtracker + loops), shelters/elevators in dead ends,
                       passage doors, builds parts + station + spawn; CellAt/IsSheltered/IsInStation
    HazardService      movement/crouch/freeze, Catch(), smoke exposure, flare-ups, Extinguish()
    PetService         spawn/rescue/carry/deposit at the station
    InteractionService doors (hot/feel, shelter fire doors), elevators, extinguisher tool + refill
    UpgradeService     BuyUpgrade remote
    WaveService        cycle Calm -> Warning -> Wave (band sweep from +Z to Z=0) -> rebuild every N waves
src/first    (ReplicatedFirst) LoadingScreen.client
src/client   (StarterPlayerScripts.Client)
  UI.luau toolkit (gradients, strokes, Pop/Interactive animations, sounds)
  SlidePose.luau  procedural slide pose (root joint Transform in Stepped)
  Joints.luau     finds pose joints on any avatar: Motor6D AND AnimationConstraint (Roblox's
                  AvatarJointUpgrade replaces Motor6D), matched by the body part they move
  CrouchPose.luau procedural crouch pose for every crouching player (root/waist/hips/knees,
                  Config.Crouch), stacked on the animated Transform with a no-accumulate guard
  Controllers: HUD, WaveVFX (client-animated wave + shake), Alarm, Crouch (+ slide),
               Menu (Shop/Pets/Safety), Hotbar (custom extinguisher button), Effects,
               Pets (bob + followers), Minimap, Sprint (+ stamina bar), Sound (world sounds),
               Leaderboard, TouchButtons (phone Crouch/Sprint above the jump button)
  Sounds.luau     plays Config.Sounds slots (Play flat/3D, Loop)
```
Rules: the server is authoritative (coins, catches, upgrades). Clients only render and send
requests. Waves are animated client-side from `startTime/startZ/speed`, so no per-frame
networking. World axes: +Z = toward the fire core, Z < 0 = fire station.

## Next steps (suggested order)
1. Playtest in Studio and fix runtime errors; tune `Config` (wave speed, calm time, shelters).
2. Balance the economy (pet income vs. upgrade costs); add rebirths.
3. Sounds, a crouch animation, nicer UI.
4. Tile kit art (owner), then themed worlds (school, hospital).
5. Later: daily quests, badges, an optional "Blaze" mode (a player controls the fire), teams, events.

## Conventions
- Tabs, StyLua config, `--!strict`, kid-friendly text (short, positive, emoji ok).
- All balance numbers belong in `Config.luau`, never hard-coded in services.
- Commits end with the Co-Authored-By line for Claude.
