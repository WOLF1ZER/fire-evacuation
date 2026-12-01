--!strict
-- Saves coins, upgrades, rescued pets and unlocked Safety Cards.
-- To test saving in Studio: publish the place, then
-- Game Settings > Security > Enable Studio Access to API Services.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pets = require(ReplicatedStorage.Shared.Pets)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Signal = require(ReplicatedStorage.Packages.Signal)

local STORE_NAME = "PlayerData_v2"
local TOP_STORE_NAME = "TopRescued_v1"
local TOP_REFRESH_SECONDS = 60
local AUTOSAVE_SECONDS = 120

export type Profile = {
	coins: number,
	upgrades: { [string]: number },
	pets: { [string]: number },
	lessons: { [string]: boolean },
	rescued: number,
	firesOut: number, -- small fires put out with the extinguisher
	survived: number, -- waves that reached you and you stayed safe
}

local DataService = {}

-- Fires (player: Player) once the profile is loaded.
DataService.ProfileLoaded = Signal.new()

local store: DataStore? = nil
local topStore: OrderedDataStore? = nil
local profiles: { [Player]: Profile } = {}
local canSave: { [Player]: boolean } = {}

-- Studio without "Enable Studio Access to API Services": retrying can never work.
-- (Roblox words this error in more than one way.)
local function isStudioNoApiAccess(err: unknown): boolean
	local text = tostring(err)
	return string.find(text, "StudioAccessToApisNotAllowed", 1, true) ~= nil
		or string.find(text, "Studio access to APIs is not allowed", 1, true) ~= nil
end

local toldAboutApiAccess = false

local function defaultProfile(): Profile
	return {
		coins = 0,
		upgrades = { Speed = 0, Carry = 0, Mask = 0, Extinguisher = 0 },
		pets = {},
		lessons = {},
		rescued = 0,
		firesOut = 0,
		survived = 0,
	}
end

local function key(player: Player): string
	return `player_{player.UserId}`
end

local function income(profile: Profile): number
	local total = 0
	for petId, count in profile.pets do
		local def = Pets.ById[petId]
		if def then
			total += def.income * count
		end
	end
	return total
end

local function snapshot(profile: Profile): Types.ProfileSnapshot
	return {
		upgrades = table.clone(profile.upgrades),
		pets = table.clone(profile.pets),
		lessons = table.clone(profile.lessons),
		rescued = profile.rescued,
	}
end

-- Pushes numbers (attributes/leaderstats) and, if `full`, the snapshot for menus.
local function sync(player: Player, full: boolean)
	local profile = profiles[player]
	if not profile then
		return
	end
	player:SetAttribute("Coins", profile.coins)
	player:SetAttribute("Income", income(profile))
	-- leaderstats feed our own leaderboard (LeaderboardController); everyone can see them.
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local cards = 0
		for _ in profile.lessons do
			cards += 1
		end
		local values: { [string]: number } = {
			Coins = math.floor(profile.coins),
			Rescued = profile.rescued,
			Fires = profile.firesOut,
			Survived = profile.survived,
			Cards = cards,
		}
		for name, value in values do
			local v = stats:FindFirstChild(name)
			if v and v:IsA("IntValue") and v.Value ~= value then
				v.Value = value
			end
		end
	end
	if full then
		Remotes.ProfileChanged:FireClient(player, snapshot(profile))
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
					profile.coins = tonumber(data.coins) or 0
					profile.rescued = tonumber(data.rescued) or 0
					profile.firesOut = tonumber(data.firesOut) or 0
					profile.survived = tonumber(data.survived) or 0
					if typeof(data.upgrades) == "table" then
						for id, level in data.upgrades do
							profile.upgrades[id] = tonumber(level) or 0
						end
					end
					if typeof(data.pets) == "table" then
						profile.pets = data.pets
					end
					if typeof(data.lessons) == "table" then
						profile.lessons = data.lessons
					end
				end
				loaded = true
				break
			end
			-- Studio without "Enable Studio Access to API Services": retrying won't help.
			if isStudioNoApiAccess(result) then
				if not toldAboutApiAccess then
					toldAboutApiAccess = true
					warn(
						"[DataService] Saving is OFF in this Studio test. To test saving: Game Settings > Security > Enable Studio Access to API Services."
					)
				end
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
	-- Never save over real data if loading failed.
	canSave[player] = loaded

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = stats
	for _, name in { "Rescued", "Fires", "Survived", "Cards" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = stats
	end
	stats.Parent = player

	sync(player, true)
	DataService.ProfileLoaded:Fire(player)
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
	-- All-time leaderboard (pets rescued)
	local ordered = topStore
	if ordered then
		local okTop, errTop = pcall(function()
			ordered:SetAsync(tostring(player.UserId), profile.rescued)
		end)
		if not okTop then
			warn(`[DataService] Leaderboard save failed: {errTop}`)
		end
	end
end

-- Reads the all-time top 10 and shares it with clients as a JSON attribute on
-- ReplicatedStorage ("TopRescued": [{ userId, name, value }]).
local nameCache: { [number]: string } = {}
local function publishTop()
	local ordered = topStore
	if not ordered then
		return
	end
	local ok, page = pcall(function()
		return ordered:GetSortedAsync(false, 10):GetCurrentPage()
	end)
	if not ok then
		if isStudioNoApiAccess(page) then
			-- Normal in Studio without API access: stop asking (saves only work when published).
			topStore = nil
			return
		end
		warn(`[DataService] Leaderboard read failed: {page}`)
		return
	end
	local list = {}
	for _, entry in page :: { any } do
		local userId = tonumber(entry.key) or 0
		local name = nameCache[userId]
		if not name then
			local okName, result = pcall(function()
				return Players:GetNameFromUserIdAsync(userId)
			end)
			local resolved: string = if okName and typeof(result) == "string" then result else `Player {userId}`
			nameCache[userId] = resolved
			name = resolved
		end
		table.insert(list, { userId = userId, name = name, value = entry.value })
	end
	ReplicatedStorage:SetAttribute("TopRescued", HttpService:JSONEncode(list))
end

function DataService.Get(player: Player): Profile?
	return profiles[player]
end

function DataService.GetUpgrade(player: Player, id: string): number
	local profile = profiles[player]
	return if profile then profile.upgrades[id] or 0 else 0
end

function DataService.AddCoins(player: Player, amount: number)
	local profile = profiles[player]
	if profile then
		profile.coins += amount
		sync(player, false)
	end
end

function DataService.TrySpend(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile or profile.coins < amount then
		return false
	end
	profile.coins -= amount
	sync(player, false)
	return true
end

function DataService.SetUpgrade(player: Player, id: string, level: number)
	local profile = profiles[player]
	if profile then
		profile.upgrades[id] = level
		sync(player, true)
	end
end

-- Returns true if this is the first pet of this kind (new in the index).
function DataService.AddPet(player: Player, petId: string): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local isNew = (profile.pets[petId] or 0) == 0
	profile.pets[petId] = (profile.pets[petId] or 0) + 1
	profile.rescued += 1
	sync(player, true)
	return isNew
end

-- Returns true if this lesson was just unlocked for the first time.
-- Leaderboard counters (saved): "firesOut" or "survived".
function DataService.AddStat(player: Player, stat: "firesOut" | "survived", amount: number)
	local profile = profiles[player]
	if profile then
		profile[stat] += amount
		sync(player, false)
	end
end

function DataService.UnlockLesson(player: Player, kind: string): boolean
	local profile = profiles[player]
	if not profile or profile.lessons[kind] then
		return false
	end
	profile.lessons[kind] = true
	sync(player, true)
	return true
end

function DataService.Init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result :: DataStore
		local okTop, top = pcall(function()
			return DataStoreService:GetOrderedDataStore(TOP_STORE_NAME)
		end)
		if okTop then
			topStore = top
		end
	else
		warn(`[DataService] DataStores unavailable, progress will not be saved: {result}`)
	end

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	-- The client asks again once its menus are listening.
	Remotes.RequestSync.OnServerEvent:Connect(function(player: Player)
		sync(player, true)
	end)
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
	-- All-time leaderboard refresh
	task.spawn(function()
		while true do
			publishTop()
			task.wait(TOP_REFRESH_SECONDS)
		end
	end)
	-- Rescued pets earn coins every second.
	task.spawn(function()
		while true do
			task.wait(1)
			for player, profile in profiles do
				local amount = income(profile)
				if amount > 0 then
					profile.coins += amount
					sync(player, false)
				end
			end
		end
	end)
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
