--!strict
-- Smoke/fire exposure, crouching, knock-outs and teammate revives.
-- Nobody dies on screen: too much exposure "knocks you out" until a teammate helps you up
-- or the firefighters rescue you at the end of the round.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local RoundState = require(script.Parent.Parent.RoundState)
local FireService = require(script.Parent.FireService)
local SafetyEventService = require(script.Parent.SafetyEventService)

local NodeState = Types.NodeState
local PROMPT_NAME = "HelpUpPrompt"

local HazardService = {}

type Tracking = { uprightInSmoke: number, crouchedInSmoke: number, flaggedUpright: boolean, flaggedLow: boolean }
local tracking: { [Player]: Tracking } = {}

local function getHumanoid(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

local function applyMovement(player: Player)
	local humanoid = getHumanoid(player)
	if not humanoid then
		return
	end
	if player:GetAttribute("KnockedOut") == true then
		humanoid.WalkSpeed = 0
		humanoid.JumpHeight = 0
		humanoid.JumpPower = 0
		return
	end
	humanoid.WalkSpeed = if player:GetAttribute("Crouching") == true then Config.CrouchWalkSpeed else Config.WalkSpeed
	humanoid.JumpHeight = if player:GetAttribute("Crouching") == true then 0 else 7.2
	humanoid.JumpPower = if player:GetAttribute("Crouching") == true then 0 else 50
end

function HazardService.Revive(player: Player)
	local p = RoundState.Get(player)
	if p then
		p.knockedOut = false
	end
	player:SetAttribute("KnockedOut", false)
	player:SetAttribute("Exposure", Config.ReviveExposure)
	local _, root = getHumanoid(player)
	if root then
		local prompt = root:FindFirstChild(PROMPT_NAME)
		if prompt then
			prompt:Destroy()
		end
	end
	applyMovement(player)
end

function HazardService.KnockOut(player: Player)
	local p = RoundState.Get(player)
	if not p or p.knockedOut or p.escaped then
		return
	end
	p.knockedOut = true
	player:SetAttribute("KnockedOut", true)
	player:SetAttribute("Crouching", false)
	applyMovement(player)
	SafetyEventService.Record(player, "KnockedOut")

	local _, root = getHumanoid(player)
	if not root then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	prompt.ActionText = "Help up"
	prompt.ObjectText = player.DisplayName
	prompt.HoldDuration = Config.ReviveHoldSeconds
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(helper: Player)
		if helper == player or not RoundState.IsActive(helper) then
			return
		end
		local state = RoundState.Get(player)
		if state and state.knockedOut then
			HazardService.Revive(player)
			SafetyEventService.Record(helper, "HelpedTeammate")
		end
	end)
end

local function step(dt: number)
	if not FireService.IsRunning() then
		return
	end
	for player, p in RoundState.participants do
		if p.escaped or p.knockedOut then
			continue
		end
		local _, root = getHumanoid(player)
		if not root then
			continue
		end

		local t = tracking[player]
		if not t then
			t = { uprightInSmoke = 0, crouchedInSmoke = 0, flaggedUpright = false, flaggedLow = false }
			tracking[player] = t
		end

		local exposure = (player:GetAttribute("Exposure") :: number?) or 0
		local crouching = player:GetAttribute("Crouching") == true
		local hazard = FireService.GetHazardAt(root.Position, Config.HazardRadius)

		if hazard == NodeState.Burning then
			exposure += Config.FireExposurePerSecond * dt
		elseif hazard == NodeState.Smoke then
			if crouching then
				exposure += Config.SmokeExposurePerSecond * Config.CrouchSmokeFactor * dt
				t.crouchedInSmoke += dt
				if not t.flaggedLow and t.crouchedInSmoke >= 2 then
					t.flaggedLow = true
					SafetyEventService.Record(player, "StayedLow")
				end
			else
				exposure += Config.SmokeExposurePerSecond * dt
				t.uprightInSmoke += dt
				if not t.flaggedUpright and t.uprightInSmoke >= Config.UprightInSmokeGraceSeconds then
					t.flaggedUpright = true
					SafetyEventService.Record(player, "StoodInSmoke")
				end
			end
		else
			exposure -= Config.ExposureRecoveryPerSecond * dt
		end

		exposure = math.clamp(exposure, 0, 100)
		player:SetAttribute("Exposure", exposure)
		if exposure >= 100 then
			HazardService.KnockOut(player)
		end
	end
end

function HazardService.BeginRound()
	table.clear(tracking)
	for player in RoundState.participants do
		player:SetAttribute("Exposure", 0)
		player:SetAttribute("KnockedOut", false)
		player:SetAttribute("Escaped", false)
		player:SetAttribute("Crouching", false)
		applyMovement(player)
	end
end

function HazardService.EndRound()
	table.clear(tracking)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Exposure", 0)
		player:SetAttribute("KnockedOut", false)
		player:SetAttribute("Escaped", false)
		player:SetAttribute("Crouching", false)
	end
end

function HazardService.Init()
	Remotes.SetCrouch.OnServerEvent:Connect(function(player: Player, crouching: unknown)
		if typeof(crouching) ~= "boolean" then
			return
		end
		if player:GetAttribute("KnockedOut") == true then
			return
		end
		player:SetAttribute("Crouching", crouching)
		applyMovement(player)
	end)

	local function onCharacter(player: Player, character: Model)
		player:SetAttribute("Crouching", false)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			applyMovement(player)
			humanoid.Died:Connect(function()
				-- Falling off the map etc. counts as "rescued by firefighters".
				local p = RoundState.Get(player)
				if p and not p.escaped then
					p.knockedOut = true
				end
			end)
		end
	end

	local function onPlayer(player: Player)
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
	Players.PlayerRemoving:Connect(function(player)
		tracking[player] = nil
	end)
end

function HazardService.Start()
	task.spawn(function()
		while true do
			local dt = task.wait(Config.HazardTickSeconds)
			step(dt)
		end
	end)
end

return HazardService
