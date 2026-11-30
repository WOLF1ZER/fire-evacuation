--!strict
-- Saves XP, rounds played and best stars per map.
-- In Studio, enable "Game Settings > Security > Enable Studio Access to API Services"
-- to test saving (the place must be published first).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ranks = require(ReplicatedStorage.Shared.Ranks)

local STORE_NAME = "PlayerData_v1"
local AUTOSAVE_SECONDS = 120

export type Profile = {
	xp: number,
	rounds: number,
	bestStars: { [string]: number },
}

local DataService = {}

local store: DataStore? = nil
local profiles: { [Player]: Profile } = {}
-- Only save players whose data loaded correctly, so a failed load never wipes real data.
local canSave: { [Player]: boolean } = {}

local function defaultProfile(): Profile
	return { xp = 0, rounds = 0, bestStars = {} }
end

local function key(player: Player): string
	return `player_{player.UserId}`
end

local function updateLeaderstats(player: Player, profile: Profile)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		return
	end
	local xpValue = stats:FindFirstChild("XP")
	local rankValue = stats:FindFirstChild("Rank")
	if xpValue and xpValue:IsA("IntValue") then
		xpValue.Value = profile.xp
	end
	if rankValue and rankValue:IsA("StringValue") then
		rankValue.Value = Ranks.ForXp(profile.xp).name
	end
end

local function load(player: Player)
	local profile = defaultProfile()
	local loaded = false

	if store then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return (store :: DataStore):GetAsync(key(player))
			end)
			if ok then
				if typeof(result) == "table" then
					local data = result :: any
					profile.xp = tonumber(data.xp) or 0
					profile.rounds = tonumber(data.rounds) or 0
					profile.bestStars = if typeof(data.bestStars) == "table" then data.bestStars else {}
				end
				loaded = true
				break
			end
			warn(`[DataService] Load failed for {player.Name} (attempt {attempt}): {result}`)
			task.wait(attempt)
		end
	end

	if player.Parent == nil then
		return
	end
	profiles[player] = profile
	canSave[player] = loaded

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local rank = Instance.new("StringValue")
	rank.Name = "Rank"
	rank.Parent = stats
	local xp = Instance.new("IntValue")
	xp.Name = "XP"
	xp.Parent = stats
	stats.Parent = player
	updateLeaderstats(player, profile)
end

local function save(player: Player)
	local profile = profiles[player]
	if not (store and profile and canSave[player]) then
		return
	end
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(key(player), function()
			return profile
		end)
	end)
	if not ok then
		warn(`[DataService] Save failed for {player.Name}: {err}`)
	end
end

function DataService.Get(player: Player): Profile?
	return profiles[player]
end

-- Returns the new total XP and rank name.
function DataService.AddRoundResult(player: Player, mapName: string, xp: number, stars: number): (number, string)
	local profile = profiles[player]
	if not profile then
		return 0, Ranks.ForXp(0).name
	end
	profile.xp += xp
	profile.rounds += 1
	profile.bestStars[mapName] = math.max(profile.bestStars[mapName] or 0, stars)
	updateLeaderstats(player, profile)
	return profile.xp, Ranks.ForXp(profile.xp).name
end

function DataService.Init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result :: DataStore
	else
		warn(`[DataService] DataStores unavailable, progress will not be saved: {result}`)
	end

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
		canSave[player] = nil
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			task.spawn(save, player)
		end
		task.wait(3)
	end)
end

function DataService.Start()
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for _, player in Players:GetPlayers() do
				task.spawn(save, player)
			end
		end
	end)
end

return DataService
