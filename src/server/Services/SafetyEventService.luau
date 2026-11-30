--!strict
-- The event bus for every safety action or mistake.
-- Scoring, quests, the AI fire director (and later the Blaze player) all listen here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Packages.Signal)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SafetyLessons = require(ReplicatedStorage.Shared.SafetyLessons)
local Types = require(ReplicatedStorage.Shared.Types)
local RoundState = require(script.Parent.Parent.RoundState)

local SafetyEventService = {}

-- Fires (player: Player, kind: SafetyEventKind)
SafetyEventService.Recorded = Signal.new()

local tipsShown: { [Player]: { [string]: boolean } } = {}

function SafetyEventService.Record(player: Player, kind: Types.SafetyEventKind)
	if RoundState.Get(player) == nil then
		return
	end
	local lesson = SafetyLessons[kind]
	if not lesson then
		warn(`[SafetyEvent] Unknown kind {kind}`)
		return
	end

	SafetyEventService.Recorded:Fire(player, kind)

	local shown = tipsShown[player]
	if not shown then
		shown = {}
		tipsShown[player] = shown
	end
	if not (lesson.tipOnce and shown[kind]) then
		shown[kind] = true
		Remotes.SafetyTip:FireClient(player, lesson.tip, not lesson.isMistake)
	end
end

-- Neutral messages that are not scored (e.g. "the door feels cool").
function SafetyEventService.Tip(player: Player, text: string, positive: boolean?)
	Remotes.SafetyTip:FireClient(player, text, positive ~= false)
end

function SafetyEventService.ResetRound()
	table.clear(tipsShown)
end

return SafetyEventService
