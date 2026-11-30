--!strict
-- Trapped pets: spawning (rarer = deeper), rescuing, carrying and dropping off at the station.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PetModels = require(ReplicatedStorage.Shared.PetModels)
local Pets = require(ReplicatedStorage.Shared.Pets)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Packages.Signal)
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
	-- Clients turn this into little 3D pets following the player (PetsController).
	player:SetAttribute("CarryingIds", table.concat(state.carrying, ","))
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

-- Fires when the last pet in this building was rescued (WaveService starts a new building).
PetService.AllRescued = Signal.new()

local function publishLeft()
	workspace:SetAttribute("PetsLeft", alive)
end

-- Pets alive in this building and where they stand (to keep them apart).
local petSpots: { [Model]: Vector3 } = {}
local MIN_GAP = 9 -- studs between pets
local JITTER = 3 -- random offset around the spawn point

local function distanceToNearestPet(position: Vector3): number
	local best = math.huge
	for _, spot in petSpots do
		best = math.min(best, (Vector3.new(spot.X, 0, spot.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude)
	end
	return best
end

-- A room without a pet if possible (random order), a spot at least MIN_GAP from other
-- pets; on a very full server, the emptiest spot found.
local function pickSpot(cells: { MazeService.Cell }): (MazeService.Cell, Vector3)
	local order = table.clone(cells)
	for i = #order, 2, -1 do
		local j = math.random(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local bestCell, bestPos, bestGap = order[1], MazeService.CellCenter(order[1]), -1
	for _, cell in order do
		local centre = MazeService.SpawnPoint(cell) -- away from furniture
		for _ = 1, 3 do
			local candidate = centre + Vector3.new(math.random(-JITTER, JITTER), 1.4, math.random(-JITTER, JITTER))
			local gap = distanceToNearestPet(candidate)
			if gap >= MIN_GAP then
				return cell, candidate
			end
			if gap > bestGap then
				bestCell, bestPos, bestGap = cell, candidate, gap
			end
		end
	end
	return bestCell, bestPos
end

-- `forcedId`: respawn a specific pet (one that a caught player dropped).
local function spawnOne(forcedId: string?)
	local maze = MazeService.Get()
	if not maze or #maze.normalCells == 0 then
		return
	end
	local cell, position = pickSpot(maze.normalCells)
	local def = (forcedId and Pets.ById[forcedId]) or Pets.RollForDepth(MazeService.Depth(cell))
	local color = Pets.RarityColors[def.rarity]

	-- The pet's 3D model ("Rig", animated on clients) + a glowing ring in its rarity color.
	local pet = Instance.new("Model")
	pet.Name = def.id
	pet:SetAttribute("PetId", def.id)
	local rig = PetModels.Build(def.id, 1)
	rig:PivotTo(CFrame.new(position) * CFrame.Angles(0, math.rad(math.random(0, 359)), 0))
	rig.Parent = pet
	local body = rig.PrimaryPart :: BasePart
	pet.PrimaryPart = body
	local ring = petPart(
		pet,
		Enum.PartType.Cylinder,
		Vector3.new(0.15, 5, 5),
		CFrame.new(position - Vector3.new(0, 1.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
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
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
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
		publishLeft()
		Remotes.SafetyTip:FireClient(
			player,
			`{def.emoji} Rescued a {def.rarity} {def.name}! Bring it to the station.`,
			true
		)
		if alive <= 0 and generation == myGeneration then
			PetService.AllRescued:Fire()
		end
	end)

	pet.Parent = getFolder()
	petSpots[pet] = position
	pet.Destroying:Connect(function()
		petSpots[pet] = nil
	end)
	alive += 1
	publishLeft()
end

function PetService.Reset()
	generation += 1
	if folder then
		folder:Destroy()
		folder = nil
	end
	alive = 0
	table.clear(petSpots)
	local P = Config.Pets
	local count = math.min(P.MaxPerBuilding, P.BasePerBuilding + P.PerPlayer * #Players:GetPlayers())
	workspace:SetAttribute("PetsTotal", count)
	for _ = 1, count do
		spawnOne()
	end
	publishLeft()
end

-- Lost when caught: the pets run back into the building (so it can still be cleared).
function PetService.DropCarried(player: Player)
	local state = PlayerState.Get(player)
	local dropped = table.clone(state.carrying)
	table.clear(state.carrying)
	setCarrying(player)
	for _, petId in dropped do
		spawnOne(petId)
	end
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
