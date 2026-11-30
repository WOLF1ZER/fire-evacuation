--!strict
-- All tuning values in one place. Balancing the game = editing this file.

local Config = {}

-- Maze ----------------------------------------------------------------------------
-- The maze is generated from a grid. Cell (1,1) is next to the fire station.
-- +Z points from the fire station (south) toward the fire core (north).
Config.Maze = {
	Width = 9, -- cells across (odd numbers look best, entrance is in the middle)
	Depth = 12, -- cells from the fire station to the fire core
	CellSize = 24, -- studs
	WallHeight = 14,
	WallThickness = 2,
	DoorwayWidth = 10, -- gap in a wall between two connected cells
	DoorHeight = 10,
	-- Chance to knock out extra walls after carving, so it isn't a perfect maze (fewer dead ends).
	LoopChance = 0.12,
	-- How many dead ends become shelter rooms (with a fire door) and elevator traps.
	Shelters = 12,
	Elevators = 2,
	-- Chance that a connection between two rooms gets a (possibly hot) door.
	PassageDoorChance = 0.14,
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
	MaxInMaze = 32,
	RespawnDelaySeconds = 8,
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

-- Audio: paste asset IDs ("rbxassetid://123") from the Creator Store. Empty = silent.
Config.Sounds = {
	Alarm = "",
	FireWave = "",
	SmokeWave = "",
}

-- Optional crouch animation ("rbxassetid://..."). Empty = camera-only crouch.
Config.CrouchAnimationId = ""

return Config
