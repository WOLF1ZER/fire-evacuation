# Fire Rescue Maze: game design

**Pitch:** Rescue trapped pets from a burning maze-building while fire and smoke waves
sweep through it. To survive the waves you have to do what you'd do in a real fire.

## Pillars
1. **A proven loop:** run in, grab, run back, upgrade (escape-the-wave genre).
2. **The safety reaction is the skill:** crouch under smoke, shelter behind closed doors, feel doors, no elevators.
3. **Kid-friendly tension:** no deaths on screen; getting caught means you're carried out.
4. **Always fresh:** a new procedural maze every few waves, and an adaptive AI wave director.

## Loop
`Calm (18–28 s: rescue pets) → Warning (6 s: alarm + what to do) → Wave (sweeps to the station) → repeat`

## Waves
| Wave | Element | Survive by |
|---|---|---|
| 💨 Smoke | Smoke | Crouching (or a closed shelter) |
| 🌫️ Heavy Smoke | Smoke | Staying low for a long time |
| 🔥 Fire | Fire | Shelter room + CLOSED fire door |
| ☄️ Flashover | Fire | Same, but very fast |

## Maze hazards
Hot doors (feel first), elevator traps, small fires (extinguisher) and big fires (go around).

## Progression
Pets (Common → Mythic, deeper = rarer) give coins per second. Upgrades: speed, carry
capacity, smoke mask, extinguisher size. Safety Cards collection: 9 lessons.
Pet index: 9 pets.

## AI wave director
- Measures skill (catch rate) and weakness (smoke vs. fire).
- Skilled players get harder/faster waves; struggling players get easier/slower ones.
- Weakness gets extra practice waves, slightly slowed.
- The first waves on a server are a fixed tutorial (Smoke, then Fire).

## Roadmap
- **Now:** playtest + bug fixes, balance, sounds.
- **Next:** tile-kit art, rebirths, daily quests, badges.
- **Later:** themed worlds (school, hospital, mall), "Blaze" mode (a player controls the fire), events.
