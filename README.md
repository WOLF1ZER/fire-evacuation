# 🔥 Fire Evacuation (Roblox)

A co-op fire-escape game where the best way to win is real fire safety.
See [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md) for the design and
[docs/MAP_CONTRACT.md](docs/MAP_CONTRACT.md) for how to build maps.

## Stack
| Tool | Purpose |
|---|---|
| **Luau** (`--!strict`) | Game code |
| **Roblox Studio** | Building maps, playtesting |
| **Rojo** | Syncs `src/` into Studio |
| **Rokit** | Pins tool versions (`rokit.toml`) |
| **Wally** | Packages (`wally.toml`): Signal, Trove |
| **Selene / StyLua** | Linting / formatting |
| **VS Code + Luau LSP** | Editor with types and autocomplete |

The code lives in Git. The place file (lobby + maps) lives on Roblox.

## First-time setup
1. Install **Rokit**:
   - Windows (PowerShell): `Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression`
   - macOS/Linux: `curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash`
   - Restart the terminal afterwards.
2. Open this folder in **VS Code** and install the recommended extensions (popup, or `.vscode/extensions.json`).
3. Run the setup script:
   - Windows: `./scripts/setup.ps1`
   - macOS/Linux: `./scripts/setup.sh`

   (It runs `rokit install`, `wally install` and generates package types.)
4. Install the Rojo Studio plugin: `rojo plugin install`

## Daily workflow
1. `rojo serve`
2. In Studio, open the place → **Plugins → Rojo → Connect**
3. Edit code in VS Code; it syncs to Studio live
4. Build maps directly in Studio (`ServerStorage.Maps`)
5. Publish the place from Studio (File → Publish to Roblox); commit code with Git

## Project layout
```
src/
├── shared/   → ReplicatedStorage.Shared       Config, Types, Remotes, SafetyLessons, Ranks, MapContract
├── server/   → ServerScriptService.Server
│   ├── Main.server.luau                       boots services (Init, then Start)
│   ├── RoundState.luau                        current round state (read by everyone)
│   ├── FireDirectors/                         AIDirector (co-op), later BlazeDirector
│   └── Services/                              Round, Map, Fire, Hazard, Interaction, SafetyEvent, Scoring, Data
└── client/   → StarterPlayerScripts.Client
    └── Controllers/                           HUD, FireVFX, Alarm, Crouch, Debrief
tools/        Studio Command Bar helpers (GenerateFireNodes, ValidateMap); not synced
docs/         Design + map contract
```

## Quick test without a real map
1. In Studio: `ServerStorage` → new Folder `Maps` → new Model `TestMap` with folders
   `Geometry`, `Spawns`, `FireNodes`, `FireOrigins`, `AssemblyPoint`.
2. Add a floor and some walls to Geometry, a spawn Part, a FireOrigin Part, and a Part
   named `Zone` in AssemblyPoint.
3. Draw a box over the room, select it, run `tools/GenerateFireNodes.luau` in the Command Bar.
4. Put a SpawnLocation in Workspace (the lobby), press **Play**.

## Tuning
All numbers (spread speed, damage, timers, door effect...) are in `src/shared/Config.luau`.
Sounds, the crouch animation and badge IDs are configured there too.

## Saving in Studio
Publish the place, then **Game Settings → Security → Enable Studio Access to API Services**.
