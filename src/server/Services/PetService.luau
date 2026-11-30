--!strict
-- Trapped pets: spawning (rarer = deeper), rescuing, carrying and dropping off at the station.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Pets = require(ReplicatedStorage.Shared.Pets)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)
local PlayerState = require(script.Parent.Parent.PlayerState)
local DataService = require(script.Parent.DataService)
local HazardService = require(script.Parent.HazardService)
local MazeService = require(script.Parent.MazeService)
local SafetyEventService = require(script.Parent.SafetyEventService)

local PetService = {}

local folder: Folder? = nil
local alive = 0
local generation = 0

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "TrappedPets"
	f.Parent = workspace
	folder = f
	return f
end

local function setCarrying(player: Player)
	local state = PlayerState.Get(player)
	player:SetAttribute("Carrying", #state.carrying)
	player:SetAttribute("CarryMax", Upgrades.CarryCapacity(DataService.GetUpgrade(player, "Carry")))
end

local function spawnOne()
	local maze = MazeService.Get()
	if not maze or #maze.normalCells == 0 then
		return
	end
	local cell = maze.normalCells[math.random(1, #maze.normalCells)]
	local def = Pets.RollForDepth(MazeService.Depth(cell))
	local color = Pets.RarityColors[def.rarity]
	local position = MazeService.CellCenter(cell) + Vector3.new(math.random(-6, 6), 2, math.random(-6, 6))

	local pet = Instance.new("Part")
	pet.Name = def.id
	pet.Shape = Enum.PartType.Ball
	pet.Size = Vector3.new(2.6, 2.6, 2.6)
	pet.Anchored = true
	pet.CanCollide = false
	pet.Color = color
	pet.Material = Enum.Material.SmoothPlastic
	pet.CFrame = CFrame.new(position)
	pet:SetAttribute("PetId", def.id)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120, 80)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	local emoji = Instance.new("TextLabel")
	emoji.BackgroundTransparency = 1
	emoji.Size = UDim2.fromScale(1, 0.65)
	emoji.TextScaled = true
	emoji.Text = def.emoji
	emoji.Parent = gui
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0, 0.65)
	label.Size = UDim2.fromScale(1, 0.35)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = def.rarity
	label.Parent = gui
	gui.Parent = pet

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Rescue"
	prompt.ObjectText = `{def.emoji} {def.name}`
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = pet

	local myGeneration = generation
	prompt.Triggered:Connect(function(player: Player)
		if pet.Parent == nil or not PlayerState.IsActive(player) then
			return
		end
		local state = PlayerState.Get(player)
		local capacity = Upgrades.CarryCapacity(DataService.GetUpgrade(player, "Carry"))
		if #state.carrying >= capacity then
			SafetyEventService.Tip(player, "🎒 Your arms are full! Bring the pets back to the 🚒 station.", false)
			return
		end
		table.insert(state.carrying, def.id)
		setCarrying(player)
		pet:Destroy()
		alive -= 1
		Remotes.SafetyTip:FireClient(
			player,
			`{def.emoji} Rescued a {def.rarity} {def.name}! Bring it to the station.`,
			true
		)
		task.delay(Config.Pets.RespawnDelaySeconds, function()
			if generation == myGeneration then
				spawnOne()
			end
		end)
	end)

	pet.Parent = getFolder()
	alive += 1
end

function PetService.Reset()
	generation += 1
	if folder then
		folder:Destroy()
		folder = nil
	end
	alive = 0
	for _ = 1, Config.Pets.MaxInMaze do
		spawnOne()
	end
end

-- Lost when caught: the pets run back into the building.
-- (Every rescue already scheduled a replacement pet, so nothing to respawn here.)
function PetService.DropCarried(player: Player)
	local state = PlayerState.Get(player)
	table.clear(state.carrying)
	setCarrying(player)
end

local function deposit(player: Player)
	local state = PlayerState.Get(player)
	if #state.carrying == 0 then
		return
	end
	local bonus = 0
	for _, petId in state.carrying do
		local def = Pets.ById[petId]
		if def then
			bonus += def.income * Config.Pets.DepositBonusMultiplier
			if DataService.AddPet(player, petId) then
				Remotes.Notice:FireClient(player, `✨ NEW PET: {def.emoji} {def.name}! (+{def.income}/s)`)
			end
		end
	end
	local count = #state.carrying
	table.clear(state.carrying)
	setCarrying(player)
	DataService.AddCoins(player, bonus)
	Remotes.SafetyTip:FireClient(player, `🚒 {count} pet(s) safe! +{bonus} coins`, true)
end

function PetService.Init()
	HazardService.Caught:Connect(function(player: Player)
		PetService.DropCarried(player)
	end)
	DataService.ProfileLoaded:Connect(setCarrying)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			setCarrying(player)
		end)
	end)
end

function PetService.Start()
	task.spawn(function()
		while true do
			task.wait(0.25)
			for _, player in Players:GetPlayers() do
				local root = PlayerState.GetRoot(player)
				if root and MazeService.IsInStation(root.Position) then
					deposit(player)
				end
			end
		end
	end)
end

return PetService
