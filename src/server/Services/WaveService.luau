--!strict
-- The main loop: Calm -> Warning -> Wave -> Calm ... and a new maze every few waves.
--
-- A wave is a band (thickness studs deep) that sweeps from the fire core (+Z) to the
-- station (Z = 0). Inside the band:
--   * Fire  -> caught, unless inside a shelter with the fire door CLOSED
--   * Smoke -> heavy exposure when standing, light when crouching (or safe in a shelter)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Types = require(ReplicatedStorage.Shared.Types)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)
local WaveTypes = require(ReplicatedStorage.Shared.WaveTypes)
local PlayerState = require(script.Parent.Parent.PlayerState)
local WaveDirector = require(script.Parent.Parent.WaveDirector)
local DataService = require(script.Parent.DataService)
local HazardService = require(script.Parent.HazardService)
local InteractionService = require(script.Parent.InteractionService)
local MazeService = require(script.Parent.MazeService)
local PetService = require(script.Parent.PetService)
local SafetyEventService = require(script.Parent.SafetyEventService)

local WaveService = {}

local director = WaveDirector.new()
local waveNumber = 0
local currentState: Types.WaveState = { phase = "Calm", waveNumber = 0 }

local function broadcast(state: Types.WaveState)
	currentState = state
	Remotes.WaveState:FireAllClients(state)
end

local function noticeAll(text: string)
	Remotes.Notice:FireAllClients(text)
end

local themeIndex = 0

-- Each new maze uses the next theme ("scene") in Config.Themes.Order.
local function buildMaze()
	local order = Config.Themes.Order
	themeIndex = themeIndex % #order + 1
	local theme = Themes[order[themeIndex]]
	local maze = MazeService.Build(theme)
	InteractionService.Setup(maze)
	PetService.Reset()
	HazardService.ClearFlares()
	return maze
end

type Tracking = { touched: boolean, sheltered: boolean, crouched: boolean, caught: boolean }

local function runWave(wave: WaveTypes.WaveType, speedMultiplier: number): WaveDirector.WaveResult
	local maze = MazeService.Get()
	local result: WaveDirector.WaveResult = { touched = 0, caughtBySmoke = 0, caughtByFire = 0 }
	if not maze then
		return result
	end

	local speed = wave.speed * speedMultiplier
	local thickness = wave.thickness
	local startZ = maze.zMax + 4
	local startTime = workspace:GetServerTimeNow()
	broadcast({
		phase = "Wave",
		waveNumber = waveNumber,
		waveId = wave.id,
		startTime = startTime,
		startZ = startZ,
		speed = speed,
		thickness = thickness,
		xMin = maze.xMin,
		xMax = maze.xMax,
	})

	local tracking: { [Player]: Tracking } = {}
	local caughtConn = HazardService.Caught:Connect(function(player: Player, cause: string)
		local t = tracking[player]
		if t and not t.caught then
			t.caught = true
			if cause == "Smoke" then
				result.caughtBySmoke += 1
			else
				result.caughtByFire += 1
			end
		end
	end)

	while true do
		local dt = task.wait(Config.Waves.TickSeconds)
		local front = startZ - speed * (workspace:GetServerTimeNow() - startTime)
		if front + thickness <= 0 then
			break
		end
		local bandMin, bandMax = math.max(front, 0), front + thickness

		for _, player in Players:GetPlayers() do
			local inSmoke = false
			local root = PlayerState.GetRoot(player)
			if root and PlayerState.IsActive(player) then
				local pos = root.Position
				local inBand = pos.Z >= bandMin
					and pos.Z <= bandMax
					and pos.X >= maze.xMin - 4
					and pos.X <= maze.xMax + 4
					and not MazeService.IsInStation(pos)
				if inBand then
					local t = tracking[player]
					if not t then
						t = { touched = true, sheltered = false, crouched = false, caught = false }
						tracking[player] = t
						result.touched += 1
					end
					if MazeService.IsSheltered(pos) then
						t.sheltered = true
					elseif wave.element == "Fire" then
						HazardService.Catch(player, "Fire")
					else
						inSmoke = true
						local crouching = player:GetAttribute("Crouching") == true
						local rate
						if crouching then
							t.crouched = true
							rate = Config.Smoke.CrouchedPerSecond
						else
							rate = Config.Smoke.UprightPerSecond
								* Upgrades.SmokeFactor(DataService.GetUpgrade(player, "Mask"))
						end
						HazardService.AddExposure(player, rate * dt, "Smoke")
					end
				end
			end
			if (player:GetAttribute("InSmoke") == true) ~= inSmoke then
				player:SetAttribute("InSmoke", inSmoke)
			end
		end
	end

	caughtConn:Disconnect()
	for _, player in Players:GetPlayers() do
		player:SetAttribute("InSmoke", false)
	end

	-- Reward the right reaction (this is what unlocks the "good" Safety Cards).
	for player, t in tracking do
		if player.Parent and not t.caught then
			DataService.AddStat(player, "survived", 1)
			if t.sheltered then
				SafetyEventService.Record(player, "ShelteredBehindDoor")
			elseif wave.element == "Smoke" and t.crouched then
				SafetyEventService.Record(player, "StayedLow")
			end
		end
	end
	return result
end

local wavesInBuilding = 0
local allRescued = false -- set by PetService when the last pet in this building is rescued

local function rebuild()
	broadcast({ phase = "Rebuild", waveNumber = waveNumber })
	noticeAll("🏗️ The building is changing! Everyone back to the station!")
	task.wait(2)
	for _, player in Players:GetPlayers() do
		if PlayerState.GetRoot(player) then
			HazardService.SendToStation(player)
		end
	end
	task.wait(0.5) -- let pets get dropped off first
	local maze = buildMaze()
	wavesInBuilding = 0
	allRescued = false
	noticeAll(`{maze.theme.icon} New building: {string.upper(maze.theme.name)}!`)
	task.wait(1.5)
end

-- Every pet is out: celebrate, short countdown, then the next building.
local function celebrateAndRebuild()
	local delay = Config.Pets.AllRescuedDelaySeconds
	noticeAll(`🎉 ALL PETS RESCUED! New building in {delay}s!`)
	broadcast({ phase = "Rebuild", waveNumber = waveNumber, endsAt = workspace:GetServerTimeNow() + delay })
	task.wait(delay)
	rebuild()
end

local function cycle()
	-- Calm: explore and rescue. New hot doors and flare-ups each time.
	InteractionService.RerollHotDoors()
	HazardService.SpawnFlares()
	local calm = math.random(Config.Waves.CalmMinSeconds, Config.Waves.CalmMaxSeconds)
	local calmEnds = workspace:GetServerTimeNow() + calm
	broadcast({ phase = "Calm", waveNumber = waveNumber, endsAt = calmEnds })
	while workspace:GetServerTimeNow() < calmEnds do
		if allRescued then
			celebrateAndRebuild()
			return -- the next cycle starts calm in the new building
		end
		task.wait(0.25)
	end

	-- Warning: tell everyone what's coming and how to survive it.
	local choice = director:Choose()
	waveNumber += 1
	wavesInBuilding += 1
	broadcast({
		phase = "Warning",
		waveNumber = waveNumber,
		waveId = choice.wave.id,
		endsAt = workspace:GetServerTimeNow() + Config.Waves.WarningSeconds,
	})
	task.wait(Config.Waves.WarningSeconds)

	director:Report(runWave(choice.wave, choice.speedMultiplier))

	-- New building when everything is rescued, or after enough waves (backup).
	if allRescued then
		celebrateAndRebuild()
	elseif wavesInBuilding >= Config.Maze.RebuildEveryWaves then
		rebuild()
	end
end

function WaveService.Init()
	PetService.AllRescued:Connect(function()
		allRescued = true
	end)
	Remotes.RequestSync.OnServerEvent:Connect(function(player: Player)
		Remotes.WaveState:FireClient(player, currentState)
	end)
end

function WaveService.Start()
	buildMaze()
	-- In Studio the first character often spawns before the maze exists (on the
	-- Baseplate's spawn, right at the maze entrance). Move everyone to the station.
	for _, player in Players:GetPlayers() do
		if PlayerState.GetRoot(player) then
			HazardService.SendToStation(player)
		end
	end
	task.spawn(function()
		while true do
			local ok, err = pcall(function()
				cycle()
			end)
			if not ok then
				warn(`[WaveService] Cycle crashed: {err}`)
				task.wait(3)
			end
		end
	end)
end

return WaveService
