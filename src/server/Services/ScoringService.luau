--!strict
-- Collects every safety event during a round and turns it into stars, XP and a
-- kid-friendly debrief: what you did well and what to do next time.
--
-- Stars:
--   ⭐ 1  Reached the assembly point
--   ⭐ 2  ...without any safety mistakes
--   ⭐ 3  ...and helped others (pulled the alarm, revived a teammate or put out a small fire)

local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SafetyLessons = require(ReplicatedStorage.Shared.SafetyLessons)
local Types = require(ReplicatedStorage.Shared.Types)
local RoundState = require(script.Parent.Parent.RoundState)
local DataService = require(script.Parent.DataService)
local SafetyEventService = require(script.Parent.SafetyEventService)

local HERO_ACTIONS: { Types.SafetyEventKind } = { "PulledAlarm", "HelpedTeammate", "ExtinguishedSmallFire" }
local PARTICIPATION_XP = 10
local XP_PER_STAR = 50

local ScoringService = {}

local counts: { [Player]: { [string]: number } } = {}

local function awardBadge(player: Player, badgeId: number)
	if badgeId == 0 then
		return
	end
	task.spawn(function()
		local ok, has = pcall(BadgeService.UserHasBadgeAsync, BadgeService, player.UserId, badgeId)
		if ok and not has then
			pcall(BadgeService.AwardBadge, BadgeService, player.UserId, badgeId)
		end
	end)
end

function ScoringService.BeginRound()
	table.clear(counts)
	for player in RoundState.participants do
		counts[player] = {}
	end
end

-- mapId is the model name (used as the save key); displayName is shown to players.
function ScoringService.EndRound(mapId: string, displayName: string)
	for player, p in RoundState.participants do
		if player.Parent == nil then
			continue
		end
		local playerCounts = counts[player] or {}

		local good: { Types.DebriefLine } = {}
		local mistakes: { Types.DebriefLine } = {}
		local points = 0
		for kind, count in playerCounts do
			local lesson = SafetyLessons[kind :: Types.SafetyEventKind]
			if lesson then
				points += lesson.points * count
				local line: Types.DebriefLine = {
					kind = kind :: Types.SafetyEventKind,
					title = lesson.title,
					tip = lesson.tip,
					count = count,
				}
				table.insert(if lesson.isMistake then mistakes else good, line)
			end
		end

		local hero = false
		for _, kind in HERO_ACTIONS do
			if (playerCounts[kind] or 0) > 0 then
				hero = true
			end
		end

		local stars = 0
		if p.escaped then
			stars = 1
			if #mistakes == 0 then
				stars += 1
			end
			if hero then
				stars += 1
			end
		end

		local xpEarned = math.max(PARTICIPATION_XP, points + stars * XP_PER_STAR)
		local totalXp, rank = DataService.AddRoundResult(player, mapId, xpEarned, stars)

		if p.escaped then
			awardBadge(player, Config.BadgeIds.FirstEscape)
		end
		if stars == 3 then
			awardBadge(player, Config.BadgeIds.PerfectEvacuation)
		end
		if (playerCounts.HelpedTeammate or 0) > 0 then
			awardBadge(player, Config.BadgeIds.Hero)
		end

		local fireStartedAt = RoundState.fireStartedAt
		local payload: Types.DebriefPayload = {
			mapName = displayName,
			escaped = p.escaped,
			escapeSeconds = if p.escapeTime and fireStartedAt
				then math.floor(p.escapeTime - fireStartedAt)
				else nil,
			stars = stars,
			xpEarned = xpEarned,
			totalXp = totalXp,
			rank = rank,
			good = good,
			mistakes = mistakes,
		}
		Remotes.Debrief:FireClient(player, payload)
	end
	table.clear(counts)
end

function ScoringService.Init()
	SafetyEventService.Recorded:Connect(function(player: Player, kind: Types.SafetyEventKind)
		local playerCounts = counts[player]
		if playerCounts then
			playerCounts[kind] = (playerCounts[kind] or 0) + 1
		end
	end)
end

return ScoringService
