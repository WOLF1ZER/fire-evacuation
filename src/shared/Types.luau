--!strict
-- Shared types used by both server and client.

export type Element = "Fire" | "Smoke"

export type WavePhase = "Calm" | "Warning" | "Wave" | "Rebuild"

-- Broadcast to clients whenever the wave cycle changes.
export type WaveState = {
	phase: WavePhase,
	waveNumber: number,
	endsAt: number?, -- workspace:GetServerTimeNow() timestamp (Calm / Warning)
	waveId: string?, -- key into WaveTypes (Warning / Wave)
	-- Wave movement (Wave phase). Clients animate locally from these numbers.
	startTime: number?,
	startZ: number?, -- front position when the wave starts (north end)
	speed: number?, -- studs per second toward -Z
	thickness: number?,
	xMin: number?,
	xMax: number?,
}

export type SafetyEventKind =
	-- good actions (unlock Safety Cards + bonus coins)
	"ShelteredBehindDoor"
	| "StayedLow"
	| "CheckedHotDoor"
	| "ExtinguishedSmallFire"
	-- mistakes (still unlock a card: you learn from mistakes!)
	| "OpenedHotDoor"
	| "UsedElevator"
	| "CaughtBySmoke"
	| "CaughtByFire"
	| "FoughtLargeFire"

export type UpgradeId = "Speed" | "Carry" | "Mask" | "Extinguisher"

-- What the client needs to draw the shop, pet index and safety cards.
export type ProfileSnapshot = {
	upgrades: { [string]: number },
	pets: { [string]: number },
	lessons: { [string]: boolean },
	rescued: number,
}

return {}
