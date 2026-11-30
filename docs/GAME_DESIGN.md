# Fire Evacuation: game design

A public Roblox game for kids and older players: a fun, tense co-op escape where
**the winning strategy is real fire safety**.

## Pillars
1. **Learn by playing.** No quizzes. Every lesson is a mechanic that helps you win.
2. **Fire reacts to you.** Closed doors slow it, mistakes feed it, the director adapts.
3. **Play with friends.** Co-op rescue, short rounds, instant replay.
4. **Kid-friendly tension.** Alarms, smoke, flickering lights; no gore, no deaths on
   screen (players get "knocked out" and rescued).

## Round loop (3–5 min)
`Intermission → Briefing → NormalWork (calm, fire starts quietly) → Evacuation (alarm) → Debrief`

## Lessons → mechanics
| Real-life lesson | Mechanic | Result |
|---|---|---|
| Raise the alarm | Pull stations | +50, hero star |
| Close doors behind you | Fire/smoke barely pass closed doors | +10, slows fire |
| Feel doors before opening | "Feel door" prompt shows if it's hot | +30 / -40 if you open a hot one |
| Stay low in smoke | Crouch cuts smoke exposure by 70% | +30 / -20 if upright |
| Use stairs, not elevators | Elevator prompt | -50 |
| Leave belongings | Belongings prompt | -30 |
| Extinguishers are for small fires | Only fires < 12s old go out | +40 / -30 |
| Help others | Revive knocked-out teammates | +60, hero star |
| Go to the assembly point | Win zone | +100 |
| Call the emergency number | Shown in briefing, localised per country | — |

## Stars
⭐ escaped  ⭐ no mistakes  ⭐ helped others (alarm, revive or extinguished a small fire)

## Progression
XP → ranks: Cadet → Trainee → Firefighter → Lieutenant → Captain → Chief.
Badges: First Escape, Perfect Evacuation, Hero. Later: cosmetic helmets and extinguisher
skins, daily quests. Monetization is cosmetic only and comes after retention is good.

## Architecture
- **Server-authoritative.** Fire, damage and score all live on the server.
- **FireService + FireDirector.** The service simulates; the director steers.
  `AIDirector` (co-op) ships now; `BlazeDirector` (a player controls the fire) comes later.
- **SafetyEventService** is the single event stream all systems listen to.
- **Map contract** (`docs/MAP_CONTRACT.md`): new maps need zero code.
- Clients render all VFX locally with distance culling, because the server only sends node state changes.

## Roadmap
| Version | Content |
|---|---|
| **MVP** | Fire station lobby, Office map, co-op 1–8, AI director, 5 core lessons, revive, stars/XP/badges |
| v1.1 | Sounds, polish, mobile tuning, difficulty modes (Junior / Normal / Hardcore) |
| **v2** | **Blaze mode**: 1 player is the fire and gets stronger from evacuees' mistakes |
| v3 | School or Restaurant Kitchen map (grease fire: no water!) |
| later | Mall, Skyscraper, Hospital; quests; cosmetics; lobby + round servers via TeleportService |
