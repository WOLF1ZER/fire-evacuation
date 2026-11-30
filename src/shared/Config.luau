--!strict
-- All tuning values in one place. Balancing the game = editing this file.

local Config = {}

-- Shown on the loading screen and in the corner, so testers can say which build they played.
Config.Version = "0.6-test"

-- Maze ----------------------------------------------------------------------------
-- The maze is generated from a grid. Cell (1,1) is next to the fire station.
-- +Z points from the fire station (south) toward the fire core (north).
Config.Maze = {
	Width = 9, -- cells across (odd numbers look best, entrance is in the middle)
	Depth = 12, -- cells from the fire station to the fire core
	CellSize = 24, -- studs
	WallHeight = 18, -- tall enough for the camera to move freely under the roof
	WallThickness = 2,
	DoorwayWidth = 10, -- gap in a wall between two connected cells
	DoorHeight = 11,
	-- Chance to knock out extra walls after carving, so it isn't a perfect maze (fewer dead ends).
	LoopChance = 0.12,
	-- How many dead ends become shelter rooms (with a fire door) and elevator traps.
	Shelters = 12,
	Elevators = 2,
	-- Chance that a connection between two rooms gets a (possibly hot) door.
	PassageDoorChance = 0.14,
	-- A roof over the maze (the minimap shows the way). It casts no shadow, so rooms stay bright.
	Roof = true,
	-- Rebuild a brand new maze every N waves.
	RebuildEveryWaves = 6,
}

Config.Base = {
	Depth = 70, -- studs of fire station area in front of the maze
	SidePadding = 20,
}

-- Waves ---------------------------------------------------------------------------
Config.Waves = {
	CalmMinSeconds = 18,
	CalmMaxSeconds = 28,
	WarningSeconds = 6,
	TickSeconds = 0.1,
	-- The first waves of a new server are always easy, so new players can learn.
	TutorialWaves = 2,
}

-- Smoke -----------------------------------------------------------------------------
Config.Smoke = {
	-- Exposure per second inside a smoke wave (100 = knocked out).
	UprightPerSecond = 70,
	CrouchedPerSecond = 6,
	RecoveryPerSecond = 15,
	-- Smoke waves float above this height, so crouching players stay in clean air.
	ClearAirHeight = 3.5,
}

-- Small fires that block corridors between waves.
Config.Flares = {
	Count = 8,
	SmallChance = 0.7,
	SmallRadius = 4,
	BigRadius = 8,
	SmallExposurePerSecond = 45,
	MinRow = 3, -- no flare-ups right next to the fire station
}

-- Players ---------------------------------------------------------------------------
Config.Player = {
	CaughtRespawnSeconds = 2.5,
	ElevatorStuckSeconds = 7,
	CrouchSpeedFactor = 0.55,
}

-- Pets -----------------------------------------------------------------------------
Config.Pets = {
	-- Each building has a fixed set of trapped pets (no respawning). More players = more pets.
	-- When the last one is rescued, the next building comes (see WaveService).
	BasePerBuilding = 20,
	PerPlayer = 4,
	MaxPerBuilding = 60,
	AllRescuedDelaySeconds = 6, -- countdown before the new building
	-- Coins paid right away for each pet brought back = its income x this.
	DepositBonusMultiplier = 15,
}

-- Doors ------------------------------------------------------------------------------
Config.Doors = {
	HotChance = 0.3, -- chance a closed passage door is hot each calm phase
	TweenSeconds = 0.3,
}

-- Extinguisher --------------------------------------------------------------------------
Config.Extinguisher = {
	Range = 14,
	ConeDot = 0.75, -- cos of half the spray angle
	CooldownSeconds = 0.5,
}

-- Learning -----------------------------------------------------------------------------
-- Coins for unlocking a Safety Card (first time a good lesson happens).
Config.LessonBonusCoins = 100

-- Crouch pose (no uploaded animation needed; see client/CrouchPose.luau).
Config.Crouch = {
	BlendSpeed = 7, -- how fast the pose blends in/out (1/seconds)
	HipDegrees = 70, -- thighs forward (R15)
	KneeDegrees = 95, -- knees bend (R15)
	DropFactor = 0.31, -- hip drop = leg length x this (keeps feet on the floor for R15)
	LeanDegrees = 20, -- upper body leans forward
	PelvisDegrees = 8,
	HipDegreesR6 = 55, -- R6 has no knees: a deep squat instead
	DropR6 = 0.9,
}

-- Slide: press crouch (C) while running to slide, then stay low.
Config.Slide = {
	Seconds = 0.7,
	SpeedMultiplier = 1.9, -- start speed = walk speed x this, slows down to crouch speed
	CooldownSeconds = 1.1,
	StaminaCost = 12,
	LeanDegrees = 55, -- how far the body leans back during the slide pose
	Drop = 1.3, -- how far the hips drop (studs)
}

-- Sprint: hold Shift (gamepad: left stick click, phone: SPRINT button). Uses stamina.
Config.Sprint = {
	SpeedMultiplier = 1.5,
	MaxStamina = 100,
	DrainPerSecond = 24, -- ~4 seconds of sprinting from full
	RegenPerSecond = 18,
	RegenDelaySeconds = 0.8, -- wait after sprinting before refilling
	MinToStart = 15,
}

-- Building themes ("scenes"). A new maze uses the next theme in this order.
Config.Themes = {
	Order = { "Apartment", "School", "Hospital", "Warehouse" },
	PropChance = 0.6, -- chance that a room gets furniture against one of its walls
	LampEvery = 2, -- a ceiling lamp in every Nth room (checkerboard)
	ExitSignChance = 0.55, -- chance a crossroads shows a green EXIT sign toward the station
	FlickerFromDepth = 0.55, -- lamps deeper than this flicker (0 = station, 1 = fire core)
}

-- Sounds ------------------------------------------------------------------------------------
-- Every sound in the game, by event. `id` is a sound asset: "rbxasset://sounds/..." files
-- ship inside Roblox and always work; for others paste an ID from the Creator Store
-- (Toolbox > Audio, e.g. "rbxassetid://1234567"). An empty id = silent.
-- `volume` 0..1, `speed` changes pitch (0.5 = deeper, 2 = higher).
export type SoundDef = { id: string, volume: number?, speed: number? }
local PING = "rbxasset://sounds/electronicpingshort.wav"
local SPLASH = "rbxasset://sounds/impact_water.mp3"
local WHOOSH = "rbxasset://sounds/Rocket whoosh 01.wav"
Config.Sounds = {
	-- Menus and rewards
	Click = { id = "rbxasset://sounds/clickfast.wav", volume = 0.4 },
	Notice = { id = PING, volume = 0.5, speed = 0.85 },
	Purchase = { id = PING, volume = 0.6, speed = 1.35 },
	Rescue = { id = PING, volume = 0.6, speed = 1.15 },
	Coins = { id = "rbxasset://sounds/victory.wav", volume = 0.45 },
	-- Player
	Caught = { id = "rbxasset://sounds/uuhhh.mp3", volume = 0.6 },
	Slide = { id = "rbxasset://sounds/swordslash.wav", volume = 0.5, speed = 0.7 },
	Crouch = { id = "rbxasset://sounds/action_get_up.mp3", volume = 0.35, speed = 0.8 },
	-- World (heard from where they happen)
	DoorOpen = { id = "rbxasset://sounds/unsheath.wav", volume = 0.35, speed = 0.55 },
	DoorClose = { id = "rbxasset://sounds/collide.wav", volume = 0.6, speed = 0.6 },
	Elevator = { id = PING, volume = 0.6, speed = 0.5 },
	Spray = { id = SPLASH, volume = 0.5, speed = 1.7 },
	Steam = { id = SPLASH, volume = 0.6, speed = 0.7 },
	-- Waves: looping rumble that gets louder as the wave comes closer
	FireWave = { id = WHOOSH, volume = 0.9, speed = 0.4 },
	SmokeWave = { id = WHOOSH, volume = 0.5, speed = 0.28 },
	-- Fire alarm: without an id the game beeps with AlarmBeep instead
	Alarm = { id = "" },
	AlarmBeep = { id = PING, volume = 0.35, speed = 1.7 },
	-- Optional loops (need a Creator Store sound): crackling fire core, truck siren
	FireAmbience = { id = "" },
	Siren = { id = "" },
} :: { [string]: SoundDef }

-- Optional crouch animation ("rbxassetid://..."). Empty = camera-only crouch.
Config.CrouchAnimationId = ""

-- Optional hotbar image for the extinguisher ("rbxassetid://..."). Empty = 🧯 emoji icon.
Config.ExtinguisherIcon = ""

return Config
