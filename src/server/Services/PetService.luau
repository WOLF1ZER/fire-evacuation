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

-- Emojis of the carried pets float above the player's head, so everyone can see them.
local function updateCarryGui(player: Player, carrying: { string })
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local gui = head:FindFirstChild("CarryGui")
	if #carrying == 0 then
		if gui then
			gui:Destroy()
		end
		return
	end
	local label: TextLabel
	if gui and gui:IsA("BillboardGui") then
		label = gui:FindFirstChildOfClass("TextLabel") :: TextLabel
	else
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "CarryGui"
		billboard.Size = UDim2.fromOffset(160, 40)
		billboard.StudsOffset = Vector3.new(0, 2.6, 0)
		billboard.MaxDistance = 80
		billboard.LightInfluence = 0
		label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.TextScaled = true
		label.Parent = billboard
		billboard.Parent = head
	end
	local text = ""
	for _, petId in carrying do
		local def = Pets.ById[petId]
		text ..= if def then def.emoji else "🐾"
	end
	label.Text = text
end

local function setCarrying(player: Player)
	local state = PlayerState.Get(player)
	player:SetAttribute("Carrying", #state.carrying)
	player:SetAttribute("CarryMax", Upgrades.CarryCapacity(DataService.GetUpgrade(player, "Carry")))
	updateCarryGui(player, state.carrying)
end

local RARE_ORDER: { [string]: number } = {}
for i, rarity in Pets.RarityOrder do
	RARE_ORDER[rarity] = i
end

local function petPart(parent: Instance, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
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

	-- A little round creature: body, ears, eyes, and a glowing ring in its rarity color.
	local pet = Instance.new("Model")
	pet.Name = def.id
	pet:SetAttribute("PetId", def.id)
	local facing = CFrame.new(position) * CFrame.Angles(0, math.rad(math.random(0, 359)), 0)
	local body = petPart(pet, Enum.PartType.Ball, Vector3.one * 2.6, facing, color)
	body.Name = "Body"
	body.CanQuery = true
	pet.PrimaryPart = body
	for _, side in { -1, 1 } do
		petPart(
			pet,
			Enum.PartType.Ball,
			Vector3.one * 0.9,
			facing * CFrame.new(side * 0.75, 1.1, 0),
			color:Lerp(Color3.new(), 0.15)
		)
		petPart(
			pet,
			Enum.PartType.Ball,
			Vector3.one * 0.42,
			facing * CFrame.new(side * 0.45, 0.35, -1.12),
			Color3.fromRGB(20, 20, 25)
		)
		petPart(
			pet,
			Enum.PartType.Ball,
			Vector3.one * 0.14,
			facing * CFrame.new(side * 0.4, 0.45, -1.32),
			Color3.new(1, 1, 1)
		)
	end
	local ring = petPart(
		pet,
		Enum.PartType.Cylinder,
		Vector3.new(0.15, 5, 5),
		CFrame.new(position - Vector3.new(0, 1.85, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color
	)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.55
	local rank = RARE_ORDER[def.rarity] or 1
	if rank >= 3 then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 6 + rank * 2
		light.Brightness = 1.5
		light.Parent = body
	end
	if rank >= 4 then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Color = ColorSequence.new(color)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new(0.5, 0)
		sparkle.Lifetime = NumberRange.new(0.8, 1.4)
		sparkle.Speed = NumberRange.new(1.5, 3)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Rate = 6 + rank * 3
		sparkle.Parent = body
	end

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
	gui.Parent = body

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Rescue"
	prompt.ObjectText = `{def.emoji} {def.name}`
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = body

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
		Remotes.Effect:FireAllClients("Rescue", body.Position, color, def.emoji)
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
	local root = PlayerState.GetRoot(player)
	if root then
		Remotes.Effect:FireAllClients("Deposit", root.Position, Color3.fromRGB(255, 205, 60), `+{bonus} 💰`)
	end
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
