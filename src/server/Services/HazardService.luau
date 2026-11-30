--!strict
-- Everything that can hurt players: smoke exposure, getting caught, flare-ups.
-- Nobody dies: getting caught means "the firefighters carry you back to the station"
-- and you lose the pets you were carrying.
-- Also owns movement (walk speed from upgrades, crouching, being frozen).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)
local PlayerState = require(script.Parent.Parent.PlayerState)
local DataService = require(script.Parent.DataService)
local MazeService = require(script.Parent.MazeService)
local SafetyEventService = require(script.Parent.SafetyEventService)

export type Cause = "Smoke" | "Fire"
export type ExtinguishResult = "extinguished" | "tooBig" | "none"

type Flare = { part: BasePart, small: boolean, radius: number }

local HazardService = {}

-- Fires (player: Player, cause: Cause) when someone gets caught.
HazardService.Caught = Signal.new()

local flares: { Flare } = {}
-- os.clock() of each player's last sprint/slide (stamina refill waits a moment after it)
local lastSprint: { [Player]: number } = {}
local flareFolder: Folder? = nil

-- Movement ------------------------------------------------------------------------------

function HazardService.ApplyMovement(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	-- We set JumpHeight below; make sure the humanoid uses it (places can default to JumpPower).
	humanoid.UseJumpPower = false
	local state = PlayerState.Get(player)
	if state.knocked or PlayerState.IsFrozen(player) then
		humanoid.WalkSpeed = 0
		humanoid.JumpHeight = 0
		return
	end
	local speed = Upgrades.WalkSpeed(DataService.GetUpgrade(player, "Speed"))
	local crouching = player:GetAttribute("Crouching") == true
	local sprinting = player:GetAttribute("Sprinting") == true and not crouching
	humanoid.WalkSpeed = if crouching
		then speed * Config.Player.CrouchSpeedFactor
		elseif sprinting then speed * Config.Sprint.SpeedMultiplier
		else speed
	humanoid.JumpHeight = if crouching then 0 else 7.2
end

function HazardService.Freeze(player: Player, seconds: number)
	local state = PlayerState.Get(player)
	state.frozenUntil = math.max(state.frozenUntil, os.clock() + seconds)
	HazardService.ApplyMovement(player)
	task.delay(seconds + 0.05, function()
		if player.Parent then
			HazardService.ApplyMovement(player)
		end
	end)
end

function HazardService.SendToStation(player: Player)
	local maze = MazeService.Get()
	local character = player.Character
	if maze and character then
		local offset = Vector3.new(math.random(-8, 8), 0, math.random(-6, 6))
		character:PivotTo(maze.spawnCFrame + offset)
	end
end

-- Getting caught ---------------------------------------------------------------------------

function HazardService.Catch(player: Player, cause: Cause)
	local state = PlayerState.Get(player)
	if state.knocked or not PlayerState.IsActive(player) then
		return
	end
	state.knocked = true
	player:SetAttribute("KnockedOut", true)
	player:SetAttribute("Crouching", false)
	player:SetAttribute("Sprinting", false)
	HazardService.ApplyMovement(player)
	SafetyEventService.Record(player, if cause == "Smoke" then "CaughtBySmoke" else "CaughtByFire")
	HazardService.Caught:Fire(player, cause)

	task.delay(Config.Player.CaughtRespawnSeconds, function()
		if player.Parent == nil then
			return
		end
		HazardService.SendToStation(player)
		state.knocked = false
		state.frozenUntil = 0
		player:SetAttribute("KnockedOut", false)
		player:SetAttribute("Exposure", 0)
		HazardService.ApplyMovement(player)
	end)
end

-- Adds smoke exposure; returns true if the player got caught.
function HazardService.AddExposure(player: Player, amount: number, cause: Cause): boolean
	local exposure = ((player:GetAttribute("Exposure") :: number?) or 0) + amount
	exposure = math.clamp(exposure, 0, 100)
	player:SetAttribute("Exposure", exposure)
	if exposure >= 100 then
		HazardService.Catch(player, cause)
		return true
	end
	return false
end

-- Flare-ups (small fires blocking corridors between waves) --------------------------------------

local function makeFlare(position: Vector3, small: boolean): Flare
	local radius = if small then Config.Flares.SmallRadius else Config.Flares.BigRadius
	local p = Instance.new("Part")
	p.Name = if small then "SmallFire" else "BigFire"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.4, radius * 2, radius * 2)
	p.CFrame = CFrame.new(position + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Material = Enum.Material.CrackedLava
	p.Color = if small then Color3.fromRGB(255, 150, 40) else Color3.fromRGB(255, 70, 20)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(60, 55, 55))
	smoke.Size = NumberSequence.new(radius * 0.6, radius * 1.6)
	smoke.Transparency = NumberSequence.new(0.5, 1)
	smoke.Lifetime = NumberRange.new(2, 3.5)
	smoke.Speed = NumberRange.new(3, 6)
	smoke.EmissionDirection = Enum.NormalId.Right -- the disc is a tipped cylinder: +X points up
	smoke.Rate = if small then 4 else 10
	smoke.Parent = p
	local fire = Instance.new("Fire")
	fire.Size = if small then 6 else 16
	fire.Heat = if small then 8 else 18
	fire.Parent = p
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 50)
	light.Range = radius * 3
	light.Brightness = 2
	light.Parent = p
	p.Parent = flareFolder
	return { part = p, small = small, radius = radius }
end

function HazardService.ClearFlares()
	for _, flare in flares do
		flare.part:Destroy()
	end
	table.clear(flares)
end

function HazardService.SpawnFlares()
	HazardService.ClearFlares()
	local maze = MazeService.Get()
	if not maze then
		return
	end
	if not flareFolder or flareFolder.Parent == nil then
		local folder = Instance.new("Folder")
		folder.Name = "Flares"
		folder.Parent = workspace
		flareFolder = folder
	end
	local candidates = {}
	for _, cell in maze.normalCells do
		if cell.y >= Config.Flares.MinRow then
			table.insert(candidates, cell)
		end
	end
	for _ = 1, math.min(Config.Flares.Count, #candidates) do
		local i = math.random(1, #candidates)
		local cell = table.remove(candidates, i) :: any
		local small = math.random() < Config.Flares.SmallChance
		local jitter = Vector3.new(math.random(-4, 4), 0, math.random(-4, 4))
		table.insert(flares, makeFlare(MazeService.CellCenter(cell) + jitter, small))
	end
end

-- Spray in a cone. Small fires go out, big ones don't.
function HazardService.Extinguish(origin: Vector3, direction: Vector3): ExtinguishResult
	local result: ExtinguishResult = "none"
	local dir = Vector3.new(direction.X, 0, direction.Z).Unit
	for i = #flares, 1, -1 do
		local flare = flares[i]
		local offset = flare.part.Position - origin
		offset = Vector3.new(offset.X, 0, offset.Z)
		local dist = offset.Magnitude
		if dist <= Config.Extinguisher.Range + flare.radius then
			local facing = dist < 0.01 or offset.Unit:Dot(dir) >= Config.Extinguisher.ConeDot
			if facing then
				if flare.small then
					Remotes.Effect:FireAllClients("Steam", flare.part.Position, Color3.new(1, 1, 1))
					flare.part:Destroy()
					table.remove(flares, i)
					result = "extinguished"
				elseif result == "none" then
					result = "tooBig"
				end
			end
		end
	end
	return result
end

local function flareStep(dt: number)
	if #flares == 0 then
		return
	end
	for _, player in Players:GetPlayers() do
		if not PlayerState.IsActive(player) then
			continue
		end
		local root = PlayerState.GetRoot(player) :: BasePart
		for _, flare in flares do
			local offset = root.Position - flare.part.Position
			if Vector3.new(offset.X, 0, offset.Z).Magnitude <= flare.radius and math.abs(offset.Y) < 8 then
				if flare.small then
					HazardService.AddExposure(player, Config.Flares.SmallExposurePerSecond * dt, "Fire")
				else
					HazardService.Catch(player, "Fire")
				end
				break
			end
		end
	end
end

-- Sprint stamina --------------------------------------------------------------------------------

local function staminaStep(dt: number)
	local S = Config.Sprint
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local stamina = (player:GetAttribute("Stamina") :: number?) or S.MaxStamina
		local sprinting = player:GetAttribute("Sprinting") == true
		local root = PlayerState.GetRoot(player)
		local moving = root ~= nil
			and Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude > 2
		if sprinting and moving then
			stamina = math.max(0, stamina - S.DrainPerSecond * dt)
			lastSprint[player] = now
			if stamina <= 0 then
				player:SetAttribute("Sprinting", false)
				HazardService.ApplyMovement(player)
			end
		elseif now - (lastSprint[player] or 0) >= S.RegenDelaySeconds then
			stamina = math.min(S.MaxStamina, stamina + S.RegenPerSecond * dt)
		end
		if stamina ~= player:GetAttribute("Stamina") then
			player:SetAttribute("Stamina", stamina)
		end
	end
end

-- Lifecycle ------------------------------------------------------------------------------------

function HazardService.Init()
	Remotes.SetCrouch.OnServerEvent:Connect(function(player: Player, crouching: unknown)
		if typeof(crouching) ~= "boolean" or PlayerState.Get(player).knocked then
			return
		end
		player:SetAttribute("Crouching", crouching)
		if crouching then
			player:SetAttribute("Sprinting", false)
		end
		HazardService.ApplyMovement(player)
	end)

	-- Sprint: the client holds Shift; the server checks stamina and sets the speed.
	Remotes.SetSprint.OnServerEvent:Connect(function(player: Player, sprinting: unknown)
		if typeof(sprinting) ~= "boolean" or PlayerState.Get(player).knocked then
			return
		end
		local stamina = (player:GetAttribute("Stamina") :: number?) or 0
		if sprinting and (player:GetAttribute("Crouching") == true or stamina < Config.Sprint.MinToStart) then
			return
		end
		player:SetAttribute("Sprinting", sprinting)
		HazardService.ApplyMovement(player)
	end)

	-- Slide: costs stamina; "SlideAt" lets every client play the slide pose on this player.
	local lastSlide: { [Player]: number } = {}
	Remotes.Slide.OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if PlayerState.Get(player).knocked or now - (lastSlide[player] or 0) < Config.Slide.CooldownSeconds * 0.8 then
			return
		end
		local stamina = (player:GetAttribute("Stamina") :: number?) or 0
		if stamina < Config.Slide.StaminaCost then
			return
		end
		lastSlide[player] = now
		lastSprint[player] = now
		player:SetAttribute("Stamina", stamina - Config.Slide.StaminaCost)
		player:SetAttribute("SlideAt", workspace:GetServerTimeNow())
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastSlide[player] = nil
		lastSprint[player] = nil
	end)

	local function onCharacter(player: Player, character: Model)
		local state = PlayerState.Get(player)
		state.knocked = false
		state.frozenUntil = 0
		table.clear(state.carrying)
		player:SetAttribute("Crouching", false)
		player:SetAttribute("Sprinting", false)
		player:SetAttribute("Stamina", Config.Sprint.MaxStamina)
		player:SetAttribute("KnockedOut", false)
		player:SetAttribute("Exposure", 0)
		player:SetAttribute("Carrying", 0)
		character:WaitForChild("Humanoid", 10)
		HazardService.ApplyMovement(player)
	end
	local function onPlayer(player: Player)
		-- Shift is the sprint key, so turn off Shift Lock (it uses the same key).
		player.DevEnableMouseLock = false
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	-- Upgrades load asynchronously; re-apply speed once the profile is there.
	DataService.ProfileLoaded:Connect(HazardService.ApplyMovement)
end

function HazardService.Start()
	task.spawn(function()
		while true do
			local dt = task.wait(0.2)
			flareStep(dt)
			staminaStep(dt)
			-- Exposure slowly recovers when not in smoke (WaveService adds smoke).
			for _, player in Players:GetPlayers() do
				local exposure = (player:GetAttribute("Exposure") :: number?) or 0
				if exposure > 0 and not PlayerState.Get(player).knocked and player:GetAttribute("InSmoke") ~= true then
					player:SetAttribute("Exposure", math.max(0, exposure - Config.Smoke.RecoveryPerSecond * dt))
				end
			end
		end
	end)
end

return HazardService
