--!strict
-- Every action the game reacts to, with the fire-safety lesson behind it.
-- Text is written for a young audience: short, clear, positive.

local Types = require(script.Parent.Types)

export type Lesson = {
	title: string,
	tip: string,
	points: number,
	isMistake: boolean,
	-- Show the in-game tip only the first time this happens in a round.
	tipOnce: boolean,
}

local Lessons: { [Types.SafetyEventKind]: Lesson } = {
	PulledAlarm = {
		title = "Raised the alarm",
		tip = "Pulling the fire alarm warns everyone in the building.",
		points = 50,
		isMistake = false,
		tipOnce = true,
	},
	ClosedDoorBehind = {
		title = "Closed doors behind you",
		tip = "Closed doors slow down fire and smoke a lot!",
		points = 10,
		isMistake = false,
		tipOnce = true,
	},
	CheckedHotDoor = {
		title = "Checked a door before opening",
		tip = "A hot door means fire on the other side. Find another way!",
		points = 30,
		isMistake = false,
		tipOnce = true,
	},
	StayedLow = {
		title = "Stayed low in smoke",
		tip = "Clean air is near the floor. Crouch when there's smoke!",
		points = 30,
		isMistake = false,
		tipOnce = true,
	},
	ExtinguishedSmallFire = {
		title = "Put out a small fire",
		tip = "Extinguishers only work on small fires that just started.",
		points = 40,
		isMistake = false,
		tipOnce = true,
	},
	HelpedTeammate = {
		title = "Helped a teammate",
		tip = "Helping others get out makes you a real hero!",
		points = 60,
		isMistake = false,
		tipOnce = false,
	},
	ReachedAssembly = {
		title = "Reached the assembly point",
		tip = "Always go to the meeting point so everyone knows you're safe.",
		points = 100,
		isMistake = false,
		tipOnce = true,
	},

	OpenedHotDoor = {
		title = "Opened a hot door",
		tip = "Feel a door with the back of your hand first. Hot = don't open!",
		points = -40,
		isMistake = true,
		tipOnce = true,
	},
	UsedElevator = {
		title = "Tried to use the elevator",
		tip = "Never use elevators in a fire. Always take the stairs!",
		points = -50,
		isMistake = true,
		tipOnce = true,
	},
	GrabbedBelongings = {
		title = "Went back for belongings",
		tip = "Leave your things behind. Nothing is worth more than you!",
		points = -30,
		isMistake = true,
		tipOnce = true,
	},
	StoodInSmoke = {
		title = "Walked upright in smoke",
		tip = "Smoke rises. Crouch down to breathe cleaner air!",
		points = -20,
		isMistake = true,
		tipOnce = true,
	},
	FoughtLargeFire = {
		title = "Tried to fight a big fire",
		tip = "Big fires are for firefighters. Get out and stay out!",
		points = -30,
		isMistake = true,
		tipOnce = true,
	},
	KnockedOut = {
		title = "Breathed too much smoke",
		tip = "Smoke is the most dangerous part of a fire. Stay low and move fast.",
		points = -20,
		isMistake = true,
		tipOnce = true,
	},
}

return Lessons
