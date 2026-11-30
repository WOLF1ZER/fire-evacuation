--!strict
-- Every safety action or mistake the game reacts to, written for a young audience.
-- The first time each one happens, the player unlocks its Safety Card.

local Types = require(script.Parent.Types)

export type Lesson = {
	card: string, -- Safety Card title
	tip: string, -- toast text when it happens
	isMistake: boolean,
	order: number, -- display order in the Safety Cards menu
}

local Lessons: { [Types.SafetyEventKind]: Lesson } = {
	ShelteredBehindDoor = {
		card = "Closed doors stop fire",
		tip = "🛡️ You closed the fire door and the fire couldn't get in!",
		isMistake = false,
		order = 1,
	},
	StayedLow = {
		card = "Stay low under smoke",
		tip = "💨 Great crouching! Clean air is near the floor.",
		isMistake = false,
		order = 2,
	},
	CheckedHotDoor = {
		card = "Feel doors before opening",
		tip = "🌡️ Hot door = fire behind it. Find another way!",
		isMistake = false,
		order = 3,
	},
	ExtinguishedSmallFire = {
		card = "Extinguishers are for SMALL fires",
		tip = "🧯 Small fire out! Only use extinguishers on small fires.",
		isMistake = false,
		order = 4,
	},
	OpenedHotDoor = {
		card = "Never open a hot door",
		tip = "Ouch! That door was hot. Feel doors first with the back of your hand (F).",
		isMistake = true,
		order = 5,
	},
	UsedElevator = {
		card = "Never use elevators in a fire",
		tip = "The elevator got stuck! In a real fire ALWAYS take the stairs.",
		isMistake = true,
		order = 6,
	},
	CaughtBySmoke = {
		card = "Smoke is the biggest danger",
		tip = "Too much smoke! Next time CROUCH (C) when smoke comes.",
		isMistake = true,
		order = 7,
	},
	CaughtByFire = {
		card = "Hide behind a closed door",
		tip = "The fire got you! Find a SHELTER and CLOSE the door before it arrives.",
		isMistake = true,
		order = 8,
	},
	FoughtLargeFire = {
		card = "Big fires are for firefighters",
		tip = "That fire is too big for an extinguisher. Go around it!",
		isMistake = true,
		order = 9,
	},
}

return Lessons
