--!strict
-- Doors (normal ones can be HOT; shelter fire doors keep fire out), elevator traps,
-- and the extinguisher tool.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)
local PlayerState = require(script.Parent.Parent.PlayerState)
local DataService = require(script.Parent.DataService)
local HazardService = require(script.Parent.HazardService)
local MazeService = require(script.Parent.MazeService)
local SafetyEventService = require(script.Parent.SafetyEventService)

local InteractionService = {}

local trove = Trove.new()
local HOT_COLOR = Color3.fromRGB(255, 80, 40)

type DoorData = { model: Model, panel: BasePart, color: Color3, setOpen: (boolean) -> () }
local passageDoors: { DoorData } = {}

local function makePrompt(parent: Instance, action: string, object: string, key: Enum.KeyCode): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.KeyboardKeyCode = key
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	trove:Add(prompt)
	return prompt
end

-- Doors -----------------------------------------------------------------------------------

local function setupDoor(door: Model)
	local panel = door:FindFirstChild("Panel")
	local hinge = door:FindFirstChild("Hinge")
	if not (panel and panel:IsA("BasePart") and hinge and hinge:IsA("BasePart")) then
		return
	end
	local isShelter = door:GetAttribute("IsShelter") == true
	local closedCf = panel.CFrame
	local openCf = hinge.CFrame * CFrame.Angles(0, math.rad(90), 0) * hinge.CFrame:ToObjectSpace(closedCf)
	local tweenInfo = TweenInfo.new(Config.Doors.TweenSeconds, Enum.EasingStyle.Quad)

	local toggle = makePrompt(panel, "Open", if isShelter then "🛡️ Fire door" else "Door", Enum.KeyCode.E)

	local function setOpen(open: boolean)
		door:SetAttribute("Open", open)
		toggle.ActionText = if open then "Close" else "Open"
		TweenService:Create(panel, tweenInfo, { CFrame = if open then openCf else closedCf }):Play()
	end
	setOpen(door:GetAttribute("StartsOpen") == true)

	trove:Connect(toggle.Triggered, function(player: Player)
		if not PlayerState.IsActive(player) then
			return
		end
		local opening = door:GetAttribute("Open") ~= true
		if opening and door:GetAttribute("Hot") == true then
			-- Backdraft! The lesson: feel doors first.
			door:SetAttribute("Hot", false)
			panel.Color = (panel:GetAttribute("BaseColor") :: Color3?) or panel.Color
			setOpen(true)
			SafetyEventService.Record(player, "OpenedHotDoor")
			HazardService.Catch(player, "Fire")
			return
		end
		setOpen(opening)
	end)

	if isShelter then
		return
	end

	panel:SetAttribute("BaseColor", panel.Color)
	local feel = makePrompt(panel, "Feel door", "Check for heat", Enum.KeyCode.F)
	feel.GamepadKeyCode = Enum.KeyCode.ButtonY
	feel.UIOffset = Vector2.new(0, 70)
	trove:Connect(feel.Triggered, function(player: Player)
		if not PlayerState.IsActive(player) or door:GetAttribute("Open") == true then
			return
		end
		if door:GetAttribute("Hot") == true then
			panel.Color = HOT_COLOR -- now everyone can see it's hot
			SafetyEventService.Record(player, "CheckedHotDoor")
		else
			SafetyEventService.Tip(player, "The door feels cool. It's safe to open.")
		end
	end)

	table.insert(passageDoors, { model = door, panel = panel, color = panel.Color, setOpen = setOpen })
end

-- Each calm phase some closed doors become hot (fire behind them).
function InteractionService.RerollHotDoors()
	for _, data in passageDoors do
		local open = data.model:GetAttribute("Open") == true
		data.model:SetAttribute("Hot", not open and math.random() < Config.Doors.HotChance)
		data.panel.Color = data.color
	end
end

-- Elevators -------------------------------------------------------------------------------

local function setupElevator(box: BasePart)
	local prompt = makePrompt(box, "Take shortcut", "🛗 Elevator", Enum.KeyCode.E)
	trove:Connect(prompt.Triggered, function(player: Player)
		if not PlayerState.IsActive(player) or PlayerState.IsFrozen(player) then
			return
		end
		SafetyEventService.Record(player, "UsedElevator")
		HazardService.Freeze(player, Config.Player.ElevatorStuckSeconds)
	end)
end

-- Extinguisher -------------------------------------------------------------------------------

local function charges(player: Player): number
	return Upgrades.ExtinguisherCharges(DataService.GetUpgrade(player, "Extinguisher"))
end

local function findTool(player: Player): Tool?
	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	local tool = (character and character:FindFirstChild("Extinguisher"))
		or (backpack and backpack:FindFirstChild("Extinguisher"))
	return if tool and tool:IsA("Tool") then tool else nil
end

local function giveExtinguisher(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack or findTool(player) then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = "Extinguisher"
	tool.CanBeDropped = false
	local function updateTip()
		local left = (tool:GetAttribute("Charges") :: number?) or 0
		tool.ToolTip = `🧯 {left} sprays left. Only works on SMALL fires!`
	end
	tool:GetAttributeChangedSignal("Charges"):Connect(updateTip)
	tool:SetAttribute("Charges", charges(player))
	updateTip()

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
		if not PlayerState.IsActive(player) or os.clock() - lastUse < Config.Extinguisher.CooldownSeconds then
			return
		end
		local left = (tool:GetAttribute("Charges") :: number?) or 0
		if left <= 0 then
			SafetyEventService.Tip(player, "🧯 Empty! It refills at the fire station.", false)
			return
		end
		lastUse = os.clock()
		tool:SetAttribute("Charges", left - 1)
		spray:Emit(40)
		local root = PlayerState.GetRoot(player)
		if not root then
			return
		end
		local result = HazardService.Extinguish(root.Position, root.CFrame.LookVector)
		if result == "extinguished" then
			SafetyEventService.Record(player, "ExtinguishedSmallFire")
		elseif result == "tooBig" then
			SafetyEventService.Record(player, "FoughtLargeFire")
		end
	end)

	tool.Parent = backpack
end

-- Refill at the station (called often; cheap).
function InteractionService.Refill(player: Player)
	local tool = findTool(player)
	if tool then
		tool:SetAttribute("Charges", charges(player))
	else
		giveExtinguisher(player)
	end
end

-- Lifecycle -------------------------------------------------------------------------------------

function InteractionService.Setup(maze: MazeService.Maze)
	trove:Clean()
	table.clear(passageDoors)
	for _, door in maze.passageDoors do
		setupDoor(door)
	end
	for _, door in maze.shelterDoors do
		setupDoor(door)
	end
	for _, box in maze.elevatorButtons do
		setupElevator(box)
	end
end

function InteractionService.Init()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid", 10)
			player:WaitForChild("Backpack", 10)
			giveExtinguisher(player)
		end)
		if player.Character then
			task.spawn(giveExtinguisher, player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

function InteractionService.Start()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local root = PlayerState.GetRoot(player)
				if root and MazeService.IsInStation(root.Position) then
					InteractionService.Refill(player)
				end
			end
		end
	end)
end

return InteractionService
