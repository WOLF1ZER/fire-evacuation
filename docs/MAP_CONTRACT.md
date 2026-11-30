# Map contract

Every map follows these rules, so **adding a new map never needs code changes**.
Build it in Studio, drop it into `ServerStorage.Maps`, and the game picks it up.

Run `tools/ValidateMap.luau` from the Command Bar (with the map selected) to check it.

## Where things go

```
Workspace
└── Lobby stuff + a SpawnLocation        ← players wait here between rounds

ServerStorage
└── Maps (Folder)
    └── Office01 (Model)                 ← model name = save key. Attribute DisplayName = "Office"
        ├── Geometry (Folder)            REQUIRED  walls, floors, ceilings, furniture
        ├── Spawns (Folder)              REQUIRED  plain Parts where players start (at desks)
        ├── FireNodes (Folder)           REQUIRED  the fire/smoke grid (see below)
        ├── FireOrigins (Folder)         REQUIRED  Parts where a fire may start
        ├── AssemblyPoint (Folder)       REQUIRED  contains one Part named "Zone"
        ├── Exits (Folder)               optional  Parts at each exit
        ├── Doors (Folder)               optional  door Models (see below)
        ├── AlarmPoints (Folder)         optional  pull stations (Part or Model)
        ├── Extinguishers (Folder)       optional  extinguishers on the wall (Part or Model)
        ├── Elevators (Folder)           optional  elevator call buttons (Part or Model)
        └── Belongings (Folder)          optional  bags/laptops that tempt players
```

**Never put a SpawnLocation inside a map.** Use plain Parts in `Spawns`.
Players return to the lobby's SpawnLocation after each round.

## Details

### Geometry
Everything solid. Fire and smoke **cannot pass through anything in Geometry** (the code
raycasts between fire nodes against this folder), so walls really stop fire. Doors must
**not** be inside Geometry, because they live in `Doors`.

### FireNodes
Small invisible Parts in a grid through every room, corridor and stairwell, about
**head height (≈5 studs above the floor)** and **≈5 studs apart** (must be closer than
`Config.NodeLinkDistance = 8`). You can organise them into subfolders per room.

Don't place them by hand. Use `tools/GenerateFireNodes.luau`:
draw a box Part over each room, select the boxes, run the script.

Optional attribute **`Flammability`** (number, default `1`):
`2` = paper storage or kitchen, `0.3` = concrete stairwell.

Every room must have nodes, or fire and smoke can't reach it. Corridors need a continuous
line of nodes, or the fire stops there.

### FireOrigins
A few Parts (3–6) where a fire can start: kitchen, server room, a bin, a printer. One is
picked randomly each round. Put them in rooms the players can reach, but not right on the spawns.

### AssemblyPoint
One big transparent Part named **`Zone`** outside the building, on the ground. Reaching it
wins the round for that player. Add a visible sign or flag next to it (inside Geometry).

### Exits
Parts at each exit door. Attribute **`Blockable = true`** lets the AI director sometimes
start a second fire there mid-round, so players must find another way out.
Make at least **two** exits.

### Doors
Each door is a **Model** with:
- **`Panel`**: the door leaf, an **Anchored** Part
- **`Hinge`**: a small Part on the hinge edge of the panel (made invisible in game)
- Optional attributes: **`FireDoor = true`** (blocks fire even better when closed),
  **`StartsOpen = true`**

Build every door **closed** in Studio. The game opens `StartsOpen` doors itself.
Frame parts can live in the same Model (or in Geometry).

### AlarmPoints / Extinguishers / Elevators / Belongings
A Part or a Model (with PrimaryPart set) each. The game adds the prompts:

| Folder | Prompt | Lesson |
|---|---|---|
| AlarmPoints | "Pull alarm" | Raise the alarm (big bonus) |
| Extinguishers | "Pick up" | Only small, new fires can be put out |
| Elevators | "Call elevator" | Never use elevators in a fire (penalty) |
| Belongings | "Take" | Leave your stuff behind (penalty) |

Name belongings nicely ("Laptop", "Backpack"), because the name is shown on the prompt.

## Checklist before playtesting
- [ ] Map Model is in `ServerStorage.Maps`
- [ ] All 5 required folders exist
- [ ] `AssemblyPoint/Zone` exists and is outside
- [ ] Fire nodes cover every room, corridor and stairwell
- [ ] At least 2 exits, at least 1 marked `Blockable`
- [ ] Doors are Models with `Panel` + `Hinge`, built closed, Panel anchored
- [ ] No SpawnLocation inside the map; the lobby has one
- [ ] `ValidateMap` prints "All good!"
