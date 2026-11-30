--!strict
-- Everything players can interact with on a map: doors, alarm pull stations,
-- extinguishers, elevators and "tempting" belongings.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local MapContract = require(ReplicatedStorage.Shared.MapContract)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local RoundState = require(script.Parent.Parent.RoundState)
local FireService = require(script.Parent.FireService)
local MapService = require(script.Parent.MapService)
local SafetyEventService = require(script.Parent.SafetyEventService)

local InteractionService = {}

-- Fires (player: Player). RoundService decides what pulling the alarm means right now.
InteractionService.AlarmPulled = Signal.new()

local trove = Trove.new()

local function makePrompt(parent: Instance, actionText: string, objectText: string?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText or ""
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	trove:Add(prompt)
	return prompt
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Doors ------------------------------------------------------------------------------

local function setupDoor(door: Model)
	local panel = door:FindFirstChild(MapContract.DoorPanel)
	local hinge = door:FindFirstChild(MapContract.DoorHinge)
	if not (panel and panel:IsA("BasePart") and hinge and hinge:IsA("BasePart")) then
		return
	end
	panel.Anchored = true
	hinge.Anchored = true
	hinge.Transparency = 1
	hinge.CanCollide = false

	local closedCFrame = panel.CFrame
	local relative = hinge.CFrame:ToObjectSpace(closedCFrame)
	local openCFrame = hinge.CFrame * CFrame.Angles(0, math.rad(90), 0) * relative
	local tweenInfo = TweenInfo.new(Config.DoorTweenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local closedByPlayer: { [Player]: boolean } = {}

	local toggle = makePrompt(panel, "Open", "Door")
	toggle.KeyboardKeyCode = Enum.KeyCode.E

	local feel = makePrompt(panel, "Feel door", "Check for heat")
	feel.KeyboardKeyCode = Enum.KeyCode.F
	feel.GamepadKeyCode = Enum.KeyCode.ButtonY
	feel.UIOffset = Vector2.new(0, 70)

	local function setOpen(open: boolean)
		door:SetAttribute("Open", open)
		toggle.ActionText = if open then "Close" else "Open"
		TweenService:Create(panel, tweenInfo, { CFrame = if open then openCFrame else closedCFrame }):Play()
	end

	setOpen(door:GetAttribute(MapContract.Attributes.StartsOpen) == true)

	trove:Connect(toggle.Triggered, function(player: Player)
		if not RoundState.IsActive(player) then
			return
		end
		local opening = door:GetAttribute("Open") ~= true
		if opening then
			if RoundState.FireStarted() and FireService.IsHotNear(panel.Position, Config.HotDoorRadius) then
				SafetyEventService.Record(player, "OpenedHotDoor")
			end
		elseif RoundState.FireStarted() and not closedByPlayer[player] then
			closedByPlayer[player] = true
			SafetyEventService.Record(player, "ClosedDoorBehind")
		end
		setOpen(opening)
	end)

	trove:Connect(feel.Triggered, function(player: Player)
		if not RoundState.IsActive(player) then
			return
		end
		if FireService.IsHotNear(panel.Position, Config.HotDoorRadius) then
			SafetyEventService.Tip(player, "🔥 The door is HOT! Don't open it. Find another way!", false)
			SafetyEventService.Record(player, "CheckedHotDoor")
		else
			SafetyEventService.Tip(player, "The door feels cool. It should be safe to open.")
		end
	end)
end

-- Alarm pull stations ----------------------------------------------------------------

local function setupAlarm(instance: Instance)
	local part = MapService.GetAttachPart(instance)
	if not part then
		return
	end
	local prompt = makePrompt(part, "Pull alarm", "Fire alarm")
	prompt.HoldDuration = 0.5
	trove:Connect(prompt.Triggered, function(player: Player)
		if RoundState.IsActive(player) then
			InteractionService.AlarmPulled:Fire(player)
		end
	end)
end

-- Elevators -------------------------------------------------------------------------------

local function setupElevator(instance: Instance)
	local part = MapService.GetAttachPart(instance)
	if not part then
		return
	end
	local prompt = makePrompt(part, "Call elevator", "Elevator")
	trove:Connect(prompt.Triggered, function(player: Player)
		if not RoundState.IsActive(player) then
			return
		end
		if RoundState.FireStarted() then
			SafetyEventService.Record(player, "UsedElevator")
		else
			SafetyEventService.Tip(player, "The elevator is under maintenance today. Take the stairs!")
		end
	end)
end

-- Belongings (bags, laptops...) -----------------------------------------------------------

local function setupBelonging(instance: Instance)
	local part = MapService.GetAttachPart(instance)
	if not part then
		return
	end
	local prompt = makePrompt(part, "Take", instance.Name)
	trove:Connect(prompt.Triggered, function(player: Player)
		if not RoundState.IsActive(player) then
			return
		end
		if RoundState.FireStarted() then
			SafetyEventService.Record(player, "GrabbedBelongings")
			instance:Destroy()
		else
			SafetyEventService.Tip(player, "Your stuff is fine here. Get back to work!")
		end
	end)
end

-- Extinguishers -------------------------------------------------------------------------

local function giveExtinguisher(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end

	local tool = Instance.new("Tool")
	tool.Name = "Extinguisher"
	tool.CanBeDropped = false
	tool.ToolTip = "Click to spray. Only works on SMALL fires!"
	tool:SetAttribute("Charges", Config.ExtinguisherCharges)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.8, 2, 0.8)
	handle.Color = Color3.fromRGB(200, 30, 30)
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local spray = Instance.new("ParticleEmitter")
	spray.Enabled = false
	spray.Color = ColorSequence.new(Color3.fromRGB(240, 240, 240))
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 3) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	spray.Lifetime = NumberRange.new(0.6, 0.9)
	spray.Speed = NumberRange.new(18, 24)
	spray.SpreadAngle = Vector2.new(12, 12)
	spray.EmissionDirection = Enum.NormalId.Front
	spray.Parent = handle

	local lastUse = 0
	tool.Activated:Connect(function()
		if not RoundState.IsActive(player) or os.clock() - lastUse < Config.ExtinguisherCooldownSeconds then
			return
		end
		lastUse = os.clock()
		local root = getRoot(player)
		if not root then
			return
		end
		spray:Emit(40)

		local charges = ((tool:GetAttribute("Charges") :: number?) or 0) - 1
		tool:SetAttribute("Charges", charges)

		local result = FireService.Extinguish(root.Position + Vector3.new(0, 1.5, 0), root.CFrame.LookVector)
		if result == "extinguished" then
			SafetyEventService.Record(player, "ExtinguishedSmallFire")
		elseif result == "tooBig" then
			SafetyEventService.Record(player, "FoughtLargeFire")
		end

		if charges <= 0 then
			SafetyEventService.Tip(player, "The extinguisher is empty!", false)
			tool:Destroy()
		end
	end)

	tool.Parent = backpack
end

local function setupExtinguisher(instance: Instance)
	local part = MapService.GetAttachPart(instance)
	if not part then
		return
	end
	local prompt = makePrompt(part, "Pick up", "Fire extinguisher")
	trove:Connect(prompt.Triggered, function(player: Player)
		if not RoundState.IsActive(player) then
			return
		end
		local character = player.Character
		local backpack = player:FindFirstChildOfClass("Backpack")
		local hasOne = (character and character:FindFirstChild("Extinguisher"))
			or (backpack and backpack:FindFirstChild("Extinguisher"))
		if hasOne then
			SafetyEventService.Tip(player, "You already have an extinguisher.")
			return
		end
		giveExtinguisher(player)
		instance:Destroy()
	end)
end

-- Lifecycle --------------------------------------------------------------------------------

function InteractionService.Setup(ctx: MapService.MapContext)
	InteractionService.Cleanup()
	for _, door in ctx.doors do
		setupDoor(door)
	end
	for _, alarm in ctx.alarmPoints do
		setupAlarm(alarm)
	end
	for _, elevator in ctx.elevators do
		setupElevator(elevator)
	end
	for _, belonging in ctx.belongings do
		setupBelonging(belonging)
	end
	for _, extinguisher in ctx.extinguishers do
		setupExtinguisher(extinguisher)
	end
end

function InteractionService.Cleanup()
	trove:Clean()
	-- Remove any extinguishers still being carried.
	for _, player in Players:GetPlayers() do
		local containers: { Instance } = {}
		local backpack = player:FindFirstChildOfClass("Backpack")
		if backpack then
			table.insert(containers, backpack)
		end
		if player.Character then
			table.insert(containers, player.Character)
		end
		for _, container in containers do
			local tool = container:FindFirstChild("Extinguisher")
			if tool then
				tool:Destroy()
			end
		end
	end
end

return InteractionService
