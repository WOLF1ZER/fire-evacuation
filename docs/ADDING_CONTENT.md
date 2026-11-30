# Adding content

The game is data-driven: pets, buildings (themes), furniture, waves, upgrades and sounds
are lists in a few files. Add an entry and the rest of the game picks it up automatically
(spawning, Pet Index, rarity odds, building rotation, map, leaderboard).

After any change: save, let Rojo sync, press Play, and check Output for red errors.

---

## A new pet (about 10 minutes)

1. **`src/shared/Pets.luau`**: add a line to `List`:
   ```lua
   { id = "Turtle", name = "Turtle", emoji = "🐢", rarity = "Rare", income = 8 },
   ```
   - `id`: a unique word, no spaces. **Never rename or remove an id after launch**:
     players' saved pets are stored by id.
   - `rarity`: one of `Common, Uncommon, Rare, Epic, Legendary, Mythic`. Rarer pets
     spawn deeper in the building automatically.
   - `income`: coins per second once rescued.
2. **3D model (optional but recommended)**: in `src/shared/PetModels.luau`, add a
   builder with the **same name as the id**, e.g. `function Builders.Turtle(add) ... end`.
   Copy an existing one (Puppy, Bunny, ...) and change shapes/colors. `add(shape, size,
   offset, color, material)` adds one part; the first part is the body.
   Without a builder the pet shows as a simple grey creature, so the game never breaks.

That's it: it now spawns, can be rescued, appears in the Pet Index (spinning 3D model),
pays income, and counts on the leaderboard.

**New rarity tier?** Also add it to `Rarity`, `RarityColors`, `RarityOrder` and
`rarityWeights` in `Pets.luau` (the odds by depth).

---

## A new building / map theme (about 20–30 minutes)

The maze layout is generated fresh every time, so a "map" here is a **theme**: materials,
colors, furniture, lighting mood.

1. **`src/shared/Themes.luau`**: copy one theme block (e.g. `School`) and rename it,
   e.g. `Mall`. Set `id = "Mall"`, a `name`, an `icon` emoji, floor/wall materials and
   colors, `props` (furniture names, see below), lamp color and lighting
   (`clockTime`, `ambient`, `haze`, `atmosphereColor`, `tint`).
2. **`src/shared/Config.luau`**: add the id to `Config.Themes.Order`
   (`{ "Apartment", "School", "Hospital", "Warehouse", "Mall" }`). Buildings rotate in
   this order.
3. **New furniture (optional)**: in `src/server/MazeProps.luau`, add
   `function Builders.Bench(parent, cf) ... end` (copy Sofa/Crates). Then use `"Bench"`
   in your theme's `props`. Keep furniture within ~8 studs wide and ~5 deep so corridors
   stay clear.

**Real art instead of code-built walls/floors:** put Models named `Floor`, `Wall` or
`WallDoorway` (sized to the grid in `Config.Maze`) into `ServerStorage.TileKit` in your
place. MazeService uses them instead of the generated parts.

**Maze size / difficulty:** `Config.Maze` (Width, Depth, Shelters, Elevators, LoopChance,
PassageDoorChance) and `Config.Pets` (pets per building).

---

## Other things you can add the same way

| What | File | Notes |
|---|---|---|
| Wave type | `src/shared/WaveTypes.luau` | element Smoke or Fire, speed, thickness, difficulty |
| Upgrade | `src/shared/Upgrades.luau` | also needs an effect where it's used (e.g. HazardService) |
| Safety Card / lesson | `src/shared/SafetyLessons.luau` + `Types.luau` | then `SafetyEventService.Record(player, "YourKind")` where it happens |
| Sound | `Config.Sounds` | paste a Creator Store id into a slot |
| Emergency number | `src/server/EmergencyNumbers.luau` | country code → number |

## Things to be careful with
- Don't rename/remove pet ids, upgrade ids or Safety Card kinds after launch (saved data).
- Changing `STORE_NAME` in DataService starts everyone's save from zero.
- Keep balance numbers in `Config.luau`, not inside services.
