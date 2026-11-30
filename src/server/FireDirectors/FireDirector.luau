--!strict
-- A FireDirector decides HOW the fire behaves: where it starts, how fast it spreads,
-- and whether it surprises players (e.g. blocking an exit).
--
-- FireService runs the simulation; the director only steers it. This split lets us add
--   * AIDirector    - co-op mode (adapts to how the team is doing)
--   * BlazeDirector - future 1-vs-many mode where a player controls the fire
-- without touching FireService.

local RoundState = require(script.Parent.Parent.RoundState)

export type FireApi = {
	igniteNearest: (position: Vector3) -> (),
	getFireOrigins: () -> { BasePart },
	getBlockableExits: () -> { BasePart },
	getElapsed: () -> number,
	getPlayerCounts: () -> RoundState.Counts,
}

export type FireDirector = {
	name: string,
	start: (api: FireApi) -> (),
	-- Multiplies the fire spread chance every tick (1 = normal).
	spreadMultiplier: (api: FireApi) -> number,
	stop: () -> (),
}

-- Type-only module (ModuleScripts must still return a value).
return {}
