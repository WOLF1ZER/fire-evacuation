--!strict
-- All tuning values live here, so balancing the game never means hunting through services.

local Config = {}

-- Round flow ---------------------------------------------------------------
Config.MinPlayers = 1
Config.IntermissionSeconds = 15
Config.BriefingSeconds = 8
-- Calm "normal office" time before the fire starts (random between min and max).
Config.NormalWorkMinSeconds = 20
Config.NormalWorkMaxSeconds = 40
-- If nobody pulls the alarm, it goes off on its own after this many seconds of fire.
Config.AutoAlarmDelaySeconds = 20
Config.EvacuationSeconds = 180
Config.DebriefSeconds = 12

-- Map names inside ServerStorage.Maps, played in this order. Empty = every map in the folder.
Config.MapRotation = {} :: { string }

-- Movement -----------------------------------------------------------------
Config.WalkSpeed = 16
Config.CrouchWalkSpeed = 9

-- Fire simulation --------------------------------------------------------------
Config.FireTickSeconds = 0.5
-- Two fire nodes closer than this (studs) with nothing solid between them are neighbours.
Config.NodeLinkDistance = 8
-- Chance per second that fire jumps to a neighbouring node (scaled by Flammability).
Config.FireSpreadRate = 0.12
-- Chance per second that smoke drifts into a neighbouring node.
Config.SmokeSpreadRate = 0.45
-- Multipliers for spreading through a CLOSED door. This is the "close doors behind you" lesson.
Config.ClosedDoorFireFactor = 0.04
Config.ClosedDoorSmokeFactor = 0.15
-- Fire doors (Attribute FireDoor = true) are even better when closed.
Config.FireDoorFactor = 0.25
-- Seconds a node burns before it burns out (it keeps smoking afterwards).
Config.BurnDurationSeconds = 60
-- A fire younger than this counts as "small" and can be put out with an extinguisher.
Config.SmallFireSeconds = 12
-- Chance that the AI director starts a second fire near an exit, blocking it.
Config.BlockExitChance = 0.35

-- Hazards ------------------------------------------------------------------
Config.HazardTickSeconds = 0.25
Config.HazardRadius = 6
-- Exposure points per second (100 = knocked out).
Config.SmokeExposurePerSecond = 7
Config.FireExposurePerSecond = 35
-- Crouching in smoke multiplies smoke exposure by this. "Stay low!"
Config.CrouchSmokeFactor = 0.3
Config.ExposureRecoveryPerSecond = 4
-- Seconds standing upright in smoke before the "stay low" tip and mistake fire.
Config.UprightInSmokeGraceSeconds = 3
Config.ReviveHoldSeconds = 2.5
Config.ReviveExposure = 40

-- Interactions -----------------------------------------------------------------
Config.HotDoorRadius = 10
Config.DoorTweenSeconds = 0.35
Config.ExtinguisherCharges = 6
Config.ExtinguisherRange = 14
-- Cosine of the half-angle of the spray cone (0.8 is about 37 degrees).
Config.ExtinguisherConeDot = 0.8
Config.ExtinguisherCooldownSeconds = 0.6

-- Client visuals ---------------------------------------------------------------
Config.VFXRenderDistance = 90
Config.SmokeFogRadius = 20

-- Audio. Upload your own sounds or pick some from the Creator Store, then paste the
-- asset IDs here ("rbxassetid://123..."). Empty strings are skipped.
Config.Sounds = {
	Alarm = "",
	FireLoop = "",
	DoorOpen = "",
	DoorClose = "",
	Extinguisher = "",
	StarEarned = "",
}

-- Optional crouch animation asset ID ("rbxassetid://..."). Empty = camera-only crouch.
Config.CrouchAnimationId = ""

-- Badge IDs from the Creator Hub. 0 = badge not created yet (skipped).
Config.BadgeIds = {
	FirstEscape = 0,
	PerfectEvacuation = 0,
	Hero = 0,
}

return Config
