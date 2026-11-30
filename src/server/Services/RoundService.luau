--!strict
-- The round loop:
--   Intermission -> Briefing -> NormalWork (fire starts quietly) -> Evacuation (alarm) -> Debrief
-- Players who pull the alarm early are rewarded; otherwise it goes off automatically.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local RoundState = require(script.Parent.Parent.RoundState)
local EmergencyNumbers = require(script.Parent.Parent.EmergencyNumbers)
local AIDirector = require(script.Parent.Parent.FireDirectors.AIDirector)
local FireService = require(script.Parent.FireService)
local HazardService = require(script.Parent.HazardService)
local InteractionService = require(script.Parent.InteractionService)
local MapService = require(script.Parent.MapService)
local SafetyEventService = require(script.Parent.SafetyEventService)
local ScoringService = require(script.Parent.ScoringService)

local RoundService = {}

local mapIndex = 0

local function setPhase(phase: Types.RoundPhase, duration: number?)
	RoundState.phase = phase
	local info: Types.PhaseInfo = {
		phase = phase,
		endsAt = if duration then workspace:GetServerTimeNow() + duration else nil,
		mapName = RoundState.mapName,
		alarm = RoundState.alarm,
	}
	RoundState.phaseInfo = info
	Remotes.PhaseChanged:FireAllClients(info)
end

local function triggerAlarm(by: Player?)
	if RoundState.alarm then
		return
	end
	RoundState.alarm = true
	if by then
		SafetyEventService.Record(by, "PulledAlarm")
	end
end

local function onAlarmPulled(player: Player)
	if RoundState.alarm then
		SafetyEventService.Tip(player, "The alarm is already ringing. Get out now!")
	elseif not RoundState.FireStarted() then
		SafetyEventService.Tip(player, "There's no fire. Only pull the alarm in a real emergency!", false)
	else
		triggerAlarm(player)
	end
end

local function checkAssembly(ctx: MapService.MapContext)
	if not RoundState.FireStarted() then
		return
	end
	for player, p in RoundState.participants do
		if p.escaped or p.knockedOut then
			continue
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and MapService.IsInAssembly(ctx, root.Position) then
			p.escaped = true
			p.escapeTime = os.clock()
			player:SetAttribute("Escaped", true)
			SafetyEventService.Record(player, "ReachedAssembly")
		end
	end
end

local function anyoneActive(): boolean
	for player in RoundState.participants do
		if player.Parent == nil then
			RoundState.participants[player] = nil
		end
	end
	return RoundState.Counts().active > 0
end

local function nextMapName(): string?
	local names = if #Config.MapRotation > 0 then Config.MapRotation else MapService.GetMapNames()
	if #names == 0 then
		return nil
	end
	mapIndex = (mapIndex % #names) + 1
	return names[mapIndex]
end

local function runRound()
	while #Players:GetPlayers() < Config.MinPlayers do
		task.wait(1)
	end

	setPhase("Intermission", Config.IntermissionSeconds)
	task.wait(Config.IntermissionSeconds)

	local mapName = nextMapName()
	if not mapName then
		warn("[RoundService] No maps found. Put a map Model in ServerStorage.Maps (see docs/MAP_CONTRACT.md).")
		task.wait(5)
		return
	end
	local ctx = MapService.Load(mapName)
	if not ctx then
		task.wait(5)
		return
	end

	-- Everyone with a living character takes part.
	RoundState.Reset(ctx.displayName)
	local list: { Player } = {}
	for _, player in Players:GetPlayers() do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			RoundState.participants[player] = { escaped = false, knockedOut = false }
			table.insert(list, player)
		end
	end
	if #list == 0 then
		MapService.Unload()
		return
	end

	SafetyEventService.ResetRound()
	ScoringService.BeginRound()
	HazardService.BeginRound()
	FireService.Build(ctx) -- before InteractionService, while all doors are still closed
	InteractionService.Setup(ctx)
	MapService.SpawnPlayers(ctx, list)

	setPhase("Briefing", Config.BriefingSeconds)
	task.wait(Config.BriefingSeconds)

	-- Calm office time. No timer on screen, so the fire is a surprise.
	setPhase("NormalWork")
	task.wait(math.random(Config.NormalWorkMinSeconds, Config.NormalWorkMaxSeconds))

	RoundState.fireStartedAt = os.clock()
	FireService.Start(AIDirector.new())

	local autoAlarmAt = os.clock() + Config.AutoAlarmDelaySeconds
	while not RoundState.alarm and os.clock() < autoAlarmAt and anyoneActive() do
		checkAssembly(ctx)
		task.wait(0.25)
	end
	triggerAlarm(nil)

	setPhase("Evacuation", Config.EvacuationSeconds)
	local endAt = os.clock() + Config.EvacuationSeconds
	while os.clock() < endAt and anyoneActive() do
		checkAssembly(ctx)
		task.wait(0.25)
	end

	-- Anyone still inside is "rescued by firefighters" (no escape star).
	setPhase("Debrief", Config.DebriefSeconds)
	ScoringService.EndRound(ctx.name, ctx.displayName)

	FireService.Stop()
	InteractionService.Cleanup()
	HazardService.EndRound()
	for player in RoundState.participants do
		if player.Parent then
			task.spawn(function()
				player:LoadCharacter()
			end)
		end
	end
	MapService.Unload()
	RoundState.Reset(nil)

	task.wait(Config.DebriefSeconds)
end

function RoundService.Init()
	InteractionService.AlarmPulled:Connect(onAlarmPulled)

	local function onPlayer(player: Player)
		task.spawn(function()
			player:SetAttribute("EmergencyNumber", EmergencyNumbers.ForPlayer(player))
		end)
		-- Catch up a player who joined mid-round.
		Remotes.PhaseChanged:FireClient(player, RoundState.phaseInfo)
		FireService.SyncPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		RoundState.participants[player] = nil
	end)
end

function RoundService.Start()
	task.spawn(function()
		while true do
			local ok, err = pcall(runRound)
			if not ok then
				warn(`[RoundService] Round crashed: {err}`)
				FireService.Stop()
				InteractionService.Cleanup()
				HazardService.EndRound()
				MapService.Unload()
				RoundState.Reset(nil)
				task.wait(3)
			end
		end
	end)
end

return RoundService
