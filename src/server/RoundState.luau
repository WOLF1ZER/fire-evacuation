--!strict
-- Single source of truth for "what is happening in the current round".
-- RoundService writes it; every other service only reads it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type Participant = {
	escaped: boolean,
	knockedOut: boolean,
	escapeTime: number?, -- os.clock() when they reached the assembly point
}

export type Counts = { total: number, active: number, escaped: number, knockedOut: number }

local RoundState = {
	phase = "Intermission" :: Types.RoundPhase,
	phaseInfo = { phase = "Intermission" } :: Types.PhaseInfo,
	mapName = nil :: string?,
	alarm = false,
	fireStartedAt = nil :: number?,
	participants = {} :: { [Player]: Participant },
}

function RoundState.Reset(mapName: string?)
	RoundState.mapName = mapName
	RoundState.alarm = false
	RoundState.fireStartedAt = nil
	table.clear(RoundState.participants)
end

function RoundState.Get(player: Player): Participant?
	return RoundState.participants[player]
end

-- Still inside the building and able to move.
function RoundState.IsActive(player: Player): boolean
	local p = RoundState.participants[player]
	return p ~= nil and not p.escaped and not p.knockedOut
end

function RoundState.FireStarted(): boolean
	return RoundState.fireStartedAt ~= nil
end

function RoundState.Counts(): Counts
	local counts: Counts = { total = 0, active = 0, escaped = 0, knockedOut = 0 }
	for _, p in RoundState.participants do
		counts.total += 1
		if p.escaped then
			counts.escaped += 1
		elseif p.knockedOut then
			counts.knockedOut += 1
		else
			counts.active += 1
		end
	end
	return counts
end

return RoundState
