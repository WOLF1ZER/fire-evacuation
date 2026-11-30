--!strict
-- Loads maps from ServerStorage.Maps, checks them against the map contract,
-- and gives every other service a ready-to-use MapContext.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MapContract = require(ReplicatedStorage.Shared.MapContract)

export type MapContext = {
	name: string,
	displayName: string,
	model: Model,
	geometry: Instance,
	spawns: { BasePart },
	fireNodes: { BasePart },
	fireOrigins: { BasePart },
	exits: { BasePart },
	doors: { Model },
	alarmPoints: { Instance },
	extinguishers: { Instance },
	elevators: { Instance },
	belongings: { Instance },
	assemblyZone: BasePart,
}

local MapService = {}

local current: MapContext? = nil

local function getMapsFolder(): Instance?
	return ServerStorage:FindFirstChild(MapContract.MapsFolder)
end

local function partsIn(folder: Instance?): { BasePart }
	local parts: { BasePart } = {}
	if folder then
		for _, d in folder:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
	end
	return parts
end

local function childrenOf(folder: Instance?): { Instance }
	return if folder then folder:GetChildren() else {}
end

local function modelsIn(folder: Instance?): { Model }
	local models: { Model } = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") then
				table.insert(models, child)
			end
		end
	end
	return models
end

-- Helper markers should be invisible and never block or touch anything.
local function hideMarkers(parts: { BasePart })
	for _, part in parts do
		part.Anchored = true
		part.Transparency = 1
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
	end
end

-- Returns the BasePart to attach prompts/effects to, for a Part or a Model.
function MapService.GetAttachPart(instance: Instance): BasePart?
	if instance:IsA("BasePart") then
		return instance
	end
	if instance:IsA("Model") and instance.PrimaryPart then
		return instance.PrimaryPart
	end
	return instance:FindFirstChildWhichIsA("BasePart", true)
end

function MapService.GetMapNames(): { string }
	local names: { string } = {}
	local folder = getMapsFolder()
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") then
				table.insert(names, child.Name)
			end
		end
		table.sort(names)
	end
	return names
end

-- Prints problems with a map. Returns false if the map can't be played.
function MapService.Validate(model: Model): boolean
	local ok = true
	for _, key in MapContract.Required do
		local folderName = (MapContract.Folders :: any)[key] :: string
		if not model:FindFirstChild(folderName) then
			warn(`[Map {model.Name}] Missing required folder "{folderName}"`)
			ok = false
		end
	end

	local assembly = model:FindFirstChild(MapContract.Folders.AssemblyPoint)
	if assembly and not assembly:FindFirstChild(MapContract.AssemblyZone) then
		warn(`[Map {model.Name}] AssemblyPoint needs a Part named "{MapContract.AssemblyZone}"`)
		ok = false
	end

	if #partsIn(model:FindFirstChild(MapContract.Folders.FireNodes)) < 10 then
		warn(`[Map {model.Name}] Very few FireNodes. Use tools/GenerateFireNodes.luau to fill rooms.`)
	end

	for _, door in modelsIn(model:FindFirstChild(MapContract.Folders.Doors)) do
		local panel = door:FindFirstChild(MapContract.DoorPanel)
		local hinge = door:FindFirstChild(MapContract.DoorHinge)
		if not (panel and panel:IsA("BasePart") and hinge and hinge:IsA("BasePart")) then
			warn(`[Map {model.Name}] Door "{door.Name}" needs BaseParts named Panel and Hinge`)
		end
	end

	for _, d in model:GetDescendants() do
		if d:IsA("SpawnLocation") then
			warn(`[Map {model.Name}] Remove SpawnLocation "{d:GetFullName()}". Use the Spawns folder instead.`)
		end
	end

	return ok
end

function MapService.Load(name: string): MapContext?
	MapService.Unload()

	local folder = getMapsFolder()
	local source = folder and folder:FindFirstChild(name)
	if not (source and source:IsA("Model")) then
		warn(`[MapService] Map "{name}" not found in ServerStorage.{MapContract.MapsFolder}`)
		return nil
	end
	if not MapService.Validate(source) then
		return nil
	end

	local model = source:Clone()
	model.Name = MapContract.ActiveMapName
	model:SetAttribute("MapName", name)

	local F = MapContract.Folders
	local assemblyFolder = model:FindFirstChild(F.AssemblyPoint) :: Instance
	local zone = assemblyFolder:FindFirstChild(MapContract.AssemblyZone) :: BasePart

	local ctx: MapContext = {
		name = name,
		displayName = (source:GetAttribute(MapContract.Attributes.DisplayName) :: string?) or name,
		model = model,
		geometry = model:FindFirstChild(F.Geometry) :: Instance,
		spawns = partsIn(model:FindFirstChild(F.Spawns)),
		fireNodes = partsIn(model:FindFirstChild(F.FireNodes)),
		fireOrigins = partsIn(model:FindFirstChild(F.FireOrigins)),
		exits = partsIn(model:FindFirstChild(F.Exits)),
		doors = modelsIn(model:FindFirstChild(F.Doors)),
		alarmPoints = childrenOf(model:FindFirstChild(F.AlarmPoints)),
		extinguishers = childrenOf(model:FindFirstChild(F.Extinguishers)),
		elevators = childrenOf(model:FindFirstChild(F.Elevators)),
		belongings = childrenOf(model:FindFirstChild(F.Belongings)),
		assemblyZone = zone,
	}

	hideMarkers(ctx.spawns)
	hideMarkers(ctx.fireNodes)
	hideMarkers(ctx.fireOrigins)
	hideMarkers(ctx.exits)
	hideMarkers({ zone })

	model.Parent = workspace
	current = ctx
	return ctx
end

function MapService.Unload()
	if current then
		current.model:Destroy()
		current = nil
	end
	local leftover = workspace:FindFirstChild(MapContract.ActiveMapName)
	if leftover then
		leftover:Destroy()
	end
end

function MapService.GetCurrent(): MapContext?
	return current
end

function MapService.SpawnPlayers(ctx: MapContext, players: { Player })
	if #ctx.spawns == 0 then
		return
	end
	for i, player in players do
		local character = player.Character
		if character then
			local spawnPart = ctx.spawns[((i - 1) % #ctx.spawns) + 1]
			character:PivotTo(spawnPart.CFrame + Vector3.new(0, 3, 0))
		end
	end
end

function MapService.IsInAssembly(ctx: MapContext, position: Vector3): boolean
	local zone = ctx.assemblyZone
	local localPos = zone.CFrame:PointToObjectSpace(position)
	local half = zone.Size / 2
	-- Generous vertical check so jumping players still count.
	return math.abs(localPos.X) <= half.X and math.abs(localPos.Z) <= half.Z and math.abs(localPos.Y) <= half.Y + 6
end

return MapService
