--!strict
-- Every kind of wave. Each element has ONE correct reaction, and that reaction is the lesson:
--   Smoke -> crouch (clean air is near the floor)
--   Fire  -> get into a shelter room and close the fire door

local Types = require(script.Parent.Types)

export type WaveType = {
	id: string,
	name: string,
	icon: string,
	element: Types.Element,
	speed: number, -- studs per second
	thickness: number, -- studs
	weight: number, -- how often the director picks it
	difficulty: number, -- 1 easy .. 3 hard (the director uses this)
	warning: string, -- shown during the warning countdown
}

local WaveTypes: { [string]: WaveType } = {
	Smoke = {
		id = "Smoke",
		name = "Smoke Wave",
		icon = "💨",
		element = "Smoke",
		speed = 16,
		thickness = 60,
		weight = 4,
		difficulty = 1,
		warning = "SMOKE is coming! CROUCH (C) to stay under it!",
	},
	Fire = {
		id = "Fire",
		name = "Fire Wave",
		icon = "🔥",
		element = "Fire",
		speed = 20,
		thickness = 30,
		weight = 4,
		difficulty = 2,
		warning = "FIRE is coming! Get into a SHELTER and CLOSE THE DOOR!",
	},
	HeavySmoke = {
		id = "HeavySmoke",
		name = "Heavy Smoke",
		icon = "🌫️",
		element = "Smoke",
		speed = 10,
		thickness = 110,
		weight = 1.5,
		difficulty = 2,
		warning = "HEAVY SMOKE! Stay low the whole time!",
	},
	Flashover = {
		id = "Flashover",
		name = "Flashover",
		icon = "☄️",
		element = "Fire",
		speed = 38,
		thickness = 30,
		weight = 1,
		difficulty = 3,
		warning = "FLASHOVER! Super fast fire! Shelter NOW!",
	},
}

return WaveTypes
