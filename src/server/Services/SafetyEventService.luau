--!strict
-- The event stream for every safety action or mistake.
-- Unlocks Safety Cards, pays the learning bonus, shows tips, and lets other systems
-- (like the wave director) react to how players are doing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SafetyLessons = require(ReplicatedStorage.Shared.SafetyLessons)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local DataService = require(script.Parent.DataService)

local SafetyEventService = {}

-- Fires (player: Player, kind: SafetyEventKind)
SafetyEventService.Recorded = Signal.new()

-- Don't spam the same tip: show it again only after this many seconds.
local TIP_COOLDOWN = 45
local lastTip: { [Player]: { [string]: number } } = {}

function SafetyEventService.Record(player: Player, kind: Types.SafetyEventKind)
	local lesson = SafetyLessons[kind]
	if not lesson then
		warn(`[SafetyEvent] Unknown kind {kind}`)
		return
	end
	SafetyEventService.Recorded:Fire(player, kind)

	if DataService.UnlockLesson(player, kind) then
		local text = `📘 New Safety Card: "{lesson.card}"`
		if not lesson.isMistake then
			DataService.AddCoins(player, Config.LessonBonusCoins)
			text ..= ` +{Config.LessonBonusCoins} coins!`
		end
		Remotes.Notice:FireClient(player, text)
	end

	local times = lastTip[player]
	if not times then
		times = {}
		lastTip[player] = times
	end
	local now = os.clock()
	if now - (times[kind] or -math.huge) >= TIP_COOLDOWN then
		times[kind] = now
		Remotes.SafetyTip:FireClient(player, lesson.tip, not lesson.isMistake)
	end
end

-- Unscored messages ("the door feels cool").
function SafetyEventService.Tip(player: Player, text: string, positive: boolean?)
	Remotes.SafetyTip:FireClient(player, text, positive ~= false)
end

function SafetyEventService.Init()
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastTip[player] = nil
	end)
end

return SafetyEventService
