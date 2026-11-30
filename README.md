# 🔥 Fire Rescue Maze (Roblox)

Rescue trapped pets from a burning maze while fire and smoke waves sweep through it.
Survive by doing what you'd do in a real fire. Design: [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md).
Full project context for Claude Code: [CLAUDE.md](CLAUDE.md).

## Stack
Luau (`--!strict`) · Roblox Studio · Rojo · Rokit · Wally (Signal, Trove) · Selene · StyLua · VS Code + Luau LSP

## First-time setup
1. Install **Rokit**:
   - Windows (PowerShell): `Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression`
   - macOS/Linux: `curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash`
2. Open the folder in **VS Code** and install the recommended extensions.
3. Run `./scripts/setup.ps1` (Windows) or `./scripts/setup.sh` (macOS/Linux).
4. Install the Rojo Studio plugin: `rojo plugin install`.

## Run it
1. `rojo serve`
2. In Studio, open a **Baseplate** place → Plugins → Rojo → **Connect**
3. Press **Play**. The maze, fire station and spawn are all built by code.

Controls: **Shift** sprint · **C** crouch (while running: **slide**) · **E** open/close/rescue · **F** feel a door · **1**/**Q** extinguisher, click to spray · **M** big map · **Tab** leaderboard.

For the best look, set **Lighting → Technology = Future** and **MaterialService → Use2022Materials = on** in Studio before publishing.

## Tuning
All numbers live in `src/shared/Config.luau`. Sounds and the crouch animation are configured there too.

## Replacing placeholder art
Put Models named `Floor`, `Wall` or `WallDoorway` in `ServerStorage.TileKit` (sized to the
grid in `Config.Maze`) and the maze uses them instead of gray boxes.

## Saving in Studio
Publish the place, then Game Settings → Security → **Enable Studio Access to API Services**.
