--!strict
-- Shared types used by both server and client.

export type RoundPhase = "Intermission" | "Briefing" | "NormalWork" | "Evacuation" | "Debrief"

export type PhaseInfo = {
	phase: RoundPhase,
	endsAt: number?, -- workspace:GetServerTimeNow() timestamp, nil = no timer
	mapName: string?,
	alarm: boolean?,
}

-- Fire node states, sent to clients as numbers to keep packets small.
export type NodeState = number
local NodeState = {
	Clear = 0,
	Smoke = 1,
	Burning = 2,
	BurntOut = 3, -- no flames left, but still smoky
}

export type FireNodeInit = { id: number, position: Vector3 }

export type SafetyEventKind =
	-- good actions
	"PulledAlarm"
	| "ClosedDoorBehind"
	| "CheckedHotDoor"
	| "StayedLow"
	| "ExtinguishedSmallFire"
	| "HelpedTeammate"
	| "ReachedAssembly"
	-- mistakes
	| "OpenedHotDoor"
	| "UsedElevator"
	| "GrabbedBelongings"
	| "StoodInSmoke"
	| "FoughtLargeFire"
	| "KnockedOut"

export type DebriefLine = { kind: SafetyEventKind, title: string, tip: string, count: number }

export type DebriefPayload = {
	mapName: string,
	escaped: boolean,
	escapeSeconds: number?,
	stars: number,
	xpEarned: number,
	totalXp: number,
	rank: string,
	good: { DebriefLine },
	mistakes: { DebriefLine },
}

return {
	NodeState = NodeState,
}
