--!strict
-- Generates a new maze (recursive backtracker + a few loops) and builds it out of parts.
--
-- Layout (top view):
--
--        +Z  ← fire core (waves start here)
--     ┌────────────────┐
--     │      maze      │   cells (1..Width) x (1..Depth)
--     └──────┐ ┌───────┘   entrance in the middle of row 1
--        fire station       Z < 0, players spawn here and drop off pets
--
-- Every piece is a placeholder. Put Models named "Floor", "Wall" or "WallDoorway" in
-- ServerStorage.TileKit to replace them with nice art (see docs/TILE_KIT.md).

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

-- Always "N" | "S" | "E" | "W". Kept as `string` because strict mode widens literal unions
-- when iterating a list, and record types (PerDir) can be indexed with a string.
type Dir = string
type PerDir<T> = { N: T, S: T, E: T, W: T }
export type CellKind = "Normal" | "Shelter" | "Elevator"

export type Cell = {
	x: number,
	y: number,
	open: PerDir<boolean>,
	kind: CellKind,
}

export type Maze = {
	model: Model,
	cells: { Cell },
	normalCells: { Cell },
	passageDoors: { Model },
	shelterDoors: { Model },
	elevatorButtons: { BasePart },
	spawnCFrame: CFrame,
	xMin: number,
	xMax: number,
	zMax: number,
}

local DIRS: { Dir } = { "N", "S", "E", "W" }
local NORTH_EAST: { Dir } = { "N", "E" } -- each edge is built once, by the cell south/west of it
local OFFSET: PerDir<{ number }> = { N = { 0, 1 }, S = { 0, -1 }, E = { 1, 0 }, W = { -1, 0 } }
local OPPOSITE: PerDir<Dir> = { N = "S", S = "N", E = "W", W = "E" }
local WORLD_DIR: PerDir<Vector3> = {
	N = Vector3.new(0, 0, 1),
	S = Vector3.new(0, 0, -1),
	E = Vector3.new(1, 0, 0),
	W = Vector3.new(-1, 0, 0),
}

local M = Config.Maze
local W, D, CS = M.Width, M.Depth, M.CellSize
local WT, WH = M.WallThickness, M.WallHeight
local DW, DH = M.DoorwayWidth, M.DoorHeight
local FLOOR_TOP = 0.1
local ENTRANCE_X = math.ceil(W / 2)

local WALL_COLOR = Color3.fromRGB(226, 220, 205)
local DOOR_COLOR = Color3.fromRGB(150, 105, 70)
local FIRE_DOOR_COLOR = Color3.fromRGB(190, 40, 40)
local SHELTER_FLOOR = Color3.fromRGB(120, 190, 130)
local NEAR_FLOOR = Color3.fromRGB(175, 185, 195)
local FAR_FLOOR = Color3.fromRGB(120, 70, 55)

local MazeService = {}

local current: Maze? = nil
local shelterDoorByCell: { [number]: Model } = {}

-- Helpers -------------------------------------------------------------------------------

local function index(x: number, y: number): number
	return (y - 1) * W + x
end

local function cellCenter(x: number, y: number): Vector3
	return Vector3.new((x - (W + 1) / 2) * CS, FLOOR_TOP, (y - 0.5) * CS)
end

local function openCount(cell: Cell): number
	local n = 0
	for _, d in DIRS do
		if cell.open[d] then
			n += 1
		end
	end
	return n
end

local function onlyOpening(cell: Cell): Dir?
	for _, d in DIRS do
		if cell.open[d] then
			return d
		end
	end
	return nil
end

local function shuffle<T>(list: { T })
	for i = #list, 2, -1 do
		local j = math.random(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Uses ServerStorage.TileKit.<name> if it exists, otherwise builds the placeholder.
local function kitPiece(name: string, cframe: CFrame, parent: Instance): boolean
	local kit = ServerStorage:FindFirstChild("TileKit")
	local template = kit and kit:FindFirstChild(name)
	if template and (template:IsA("Model") or template:IsA("BasePart")) then
		local clone = template:Clone()
		clone:PivotTo(cframe)
		clone.Parent = parent
		return true
	end
	return false
end

local function billboard(parent: BasePart, text: string, color: Color3, size: UDim2)
	local gui = Instance.new("BillboardGui")
	gui.Size = size
	gui.StudsOffset = Vector3.new(0, 0, 0)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	gui.Parent = parent
end

-- Generation ------------------------------------------------------------------------------

local function generate(): { Cell }
	local cells: { Cell } = {}
	for y = 1, D do
		for x = 1, W do
			cells[index(x, y)] =
				{ x = x, y = y, open = { N = false, S = false, E = false, W = false }, kind = "Normal" }
		end
	end

	local function neighbor(cell: Cell, d: Dir): Cell?
		local o = OFFSET[d]
		local nx, ny = cell.x + o[1], cell.y + o[2]
		if nx < 1 or nx > W or ny < 1 or ny > D then
			return nil
		end
		return cells[index(nx, ny)]
	end

	-- Recursive backtracker (iterative) from the entrance.
	local visited: { [Cell]: boolean } = {}
	local start = cells[index(ENTRANCE_X, 1)]
	local stack = { start }
	visited[start] = true
	while #stack > 0 do
		local cell = stack[#stack]
		local options: { Dir } = {}
		for _, d in DIRS do
			local n = neighbor(cell, d)
			if n and not visited[n] then
				table.insert(options, d)
			end
		end
		if #options == 0 then
			table.remove(stack)
		else
			local d = options[math.random(1, #options)]
			local n = neighbor(cell, d) :: Cell
			cell.open[d] = true
			n.open[OPPOSITE[d]] = true
			visited[n] = true
			table.insert(stack, n)
		end
	end

	-- Dead ends become shelters / elevators. Spread shelters evenly over the depth.
	local deadEnds: { Cell } = {}
	for _, cell in cells do
		if cell ~= start and cell.y >= 2 and openCount(cell) == 1 then
			table.insert(deadEnds, cell)
		end
	end
	shuffle(deadEnds)
	table.sort(deadEnds, function(a, b)
		return a.y < b.y
	end)
	local wanted = math.min(M.Shelters, #deadEnds)
	if wanted > 0 then
		local step = #deadEnds / wanted
		for i = 0, wanted - 1 do
			deadEnds[math.floor(i * step) + 1].kind = "Shelter"
		end
	end
	local elevatorCandidates: { Cell } = {}
	for _, cell in deadEnds do
		if cell.kind == "Normal" and cell.y >= 4 then
			table.insert(elevatorCandidates, cell)
		end
	end
	shuffle(elevatorCandidates)
	for i = 1, math.min(M.Elevators, #elevatorCandidates) do
		elevatorCandidates[i].kind = "Elevator"
	end

	-- Knock out a few extra walls so there are loops (never into special rooms).
	for _, cell in cells do
		for _, d in NORTH_EAST do
			local n = neighbor(cell, d)
			if
				n
				and not cell.open[d]
				and cell.kind == "Normal"
				and n.kind == "Normal"
				and math.random() < M.LoopChance
			then
				cell.open[d] = true
				n.open[OPPOSITE[d]] = true
			end
		end
	end

	start.open.S = true -- entrance to the fire station
	return cells
end

-- Building ------------------------------------------------------------------------------------

type EdgeDoor = string? -- "Passage" | "Shelter" | nil (see Dir for why it is a string)

local function buildEdge(parent: Instance, center: Vector3, rotated: boolean, open: boolean, door: EdgeDoor): Model?
	local base = CFrame.new(center) * (if rotated then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity)
	local length = CS + WT

	if not open then
		local cf = base * CFrame.new(0, WH / 2, 0)
		if not kitPiece("Wall", cf, parent) then
			part(parent, "Wall", Vector3.new(length, WH, WT), cf, WALL_COLOR)
		end
		return nil
	end

	local doorwayCf = base * CFrame.new(0, WH / 2, 0)
	if not kitPiece("WallDoorway", doorwayCf, parent) then
		local segment = (length - DW) / 2
		local offset = DW / 2 + segment / 2
		part(parent, "Wall", Vector3.new(segment, WH, WT), base * CFrame.new(-offset, WH / 2, 0), WALL_COLOR)
		part(parent, "Wall", Vector3.new(segment, WH, WT), base * CFrame.new(offset, WH / 2, 0), WALL_COLOR)
		part(parent, "Lintel", Vector3.new(DW, WH - DH, WT), base * CFrame.new(0, DH + (WH - DH) / 2, 0), WALL_COLOR)
	end

	if not door then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = if door == "Shelter" then "FireDoor" else "Door"
	local panel = part(
		model,
		"Panel",
		Vector3.new(DW - 0.2, DH - 0.1, 0.6),
		base * CFrame.new(0, DH / 2, 0),
		if door == "Shelter" then FIRE_DOOR_COLOR else DOOR_COLOR
	)
	panel.Material = if door == "Shelter" then Enum.Material.DiamondPlate else Enum.Material.Wood
	local hinge = part(model, "Hinge", Vector3.new(0.4, DH, 0.4), base * CFrame.new(-DW / 2, DH / 2, 0), DOOR_COLOR)
	hinge.Transparency = 1
	hinge.CanCollide = false
	model.PrimaryPart = panel
	model:SetAttribute("IsShelter", door == "Shelter")
	model:SetAttribute("StartsOpen", door == "Shelter")
	model.Parent = parent
	return model
end

local function edgeKey(x: number, y: number, side: Dir): string
	return `{x},{y},{side}`
end

-- Edge key for the side `d` of cell (x, y), normalised to N/E of some cell.
local function keyFor(cell: Cell, d: Dir): string
	if d == "N" then
		return edgeKey(cell.x, cell.y, "N")
	elseif d == "S" then
		return edgeKey(cell.x, cell.y - 1, "N")
	elseif d == "E" then
		return edgeKey(cell.x, cell.y, "E")
	end
	return edgeKey(cell.x - 1, cell.y, "E")
end

local function buildStation(parent: Instance): CFrame
	local B = Config.Base
	local width = W * CS + B.SidePadding * 2
	local half = width / 2
	local mazeHalf = W * CS / 2
	local folder = Instance.new("Folder")
	folder.Name = "FireStation"
	folder.Parent = parent

	part(
		folder,
		"Floor",
		Vector3.new(width, 1, B.Depth),
		CFrame.new(0, FLOOR_TOP - 0.5, -B.Depth / 2),
		Color3.fromRGB(165, 60, 55)
	)
	-- Fences
	local h = WH
	part(folder, "Fence", Vector3.new(width, h, WT), CFrame.new(0, h / 2, -B.Depth), WALL_COLOR)
	part(folder, "Fence", Vector3.new(WT, h, B.Depth), CFrame.new(-half, h / 2, -B.Depth / 2), WALL_COLOR)
	part(folder, "Fence", Vector3.new(WT, h, B.Depth), CFrame.new(half, h / 2, -B.Depth / 2), WALL_COLOR)
	local gap = half - mazeHalf
	part(folder, "Fence", Vector3.new(gap, h, WT), CFrame.new(-mazeHalf - gap / 2, h / 2, 0), WALL_COLOR)
	part(folder, "Fence", Vector3.new(gap, h, WT), CFrame.new(mazeHalf + gap / 2, h / 2, 0), WALL_COLOR)

	local sign = part(folder, "Sign", Vector3.new(1, 1, 1), CFrame.new(0, 12, -B.Depth + 4), WALL_COLOR)
	sign.Transparency = 1
	sign.CanCollide = false
	billboard(
		sign,
		"🚒 FIRE STATION\nBring rescued pets here!",
		Color3.fromRGB(255, 230, 120),
		UDim2.fromOffset(360, 110)
	)

	-- Our own spawn; any other SpawnLocation in the place is switched off.
	for _, d in workspace:GetDescendants() do
		if d:IsA("SpawnLocation") and d.Name ~= "StationSpawn" then
			d.Enabled = false
		end
	end
	local spawnCf = CFrame.new(0, FLOOR_TOP + 0.5, -B.Depth * 0.6)
	local existing = workspace:FindFirstChild("StationSpawn")
	if not existing then
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "StationSpawn"
		spawn.Anchored = true
		spawn.Size = Vector3.new(12, 1, 12)
		spawn.CFrame = spawnCf
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Color = Color3.fromRGB(255, 200, 60)
		spawn.Material = Enum.Material.Neon
		spawn.Transparency = 0.6
		spawn.CanCollide = false
		spawn.Parent = workspace
	end
	return spawnCf + Vector3.new(0, 3, 0)
end

local function buildFireCore(parent: Instance)
	local zMax = D * CS
	local core = part(
		parent,
		"FireCore",
		Vector3.new(W * CS, 2, 16),
		CFrame.new(0, FLOOR_TOP, zMax + 10),
		Color3.fromRGB(255, 110, 30)
	)
	core.Material = Enum.Material.Neon
	for i = 1, W do
		local position = cellCenter(i, D) + Vector3.new(0, 2, CS / 2 + 10)
		local anchor = part(parent, "CoreFlame", Vector3.new(1, 1, 1), CFrame.new(position), Color3.new())
		anchor.Transparency = 1
		anchor.CanCollide = false
		local fire = Instance.new("Fire")
		fire.Size = 18
		fire.Heat = 20
		fire.Parent = anchor
	end
end

local function build(cells: { Cell }): Maze
	local model = Instance.new("Model")
	model.Name = "Maze"
	local floors = Instance.new("Folder")
	floors.Name = "Floors"
	floors.Parent = model
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	walls.Parent = model
	local doorsFolder = Instance.new("Folder")
	doorsFolder.Name = "Doors"
	doorsFolder.Parent = model
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = model

	-- Decide which edges get doors.
	local edgeDoors: { [string]: EdgeDoor } = {}
	for _, cell in cells do
		if cell.kind == "Shelter" then
			local d = onlyOpening(cell)
			if d then
				edgeDoors[keyFor(cell, d)] = "Shelter"
			end
		end
	end
	for _, cell in cells do
		for _, d in NORTH_EAST do
			local key = keyFor(cell, d)
			if cell.open[d] and edgeDoors[key] == nil and cell.kind == "Normal" then
				local o = OFFSET[d]
				local nx, ny = cell.x + o[1], cell.y + o[2]
				local n = cells[index(nx, ny)]
				if n and n.kind == "Normal" and math.random() < M.PassageDoorChance then
					edgeDoors[key] = "Passage"
				end
			end
		end
	end

	local passageDoors: { Model } = {}
	local shelterDoors: { Model } = {}
	local elevatorButtons: { BasePart } = {}
	local normalCells: { Cell } = {}
	table.clear(shelterDoorByCell)

	local function track(door: Model?, kind: EdgeDoor, a: Cell, b: Cell?)
		if not door then
			return
		end
		if kind == "Shelter" then
			table.insert(shelterDoors, door)
			local shelter = if a.kind == "Shelter" then a elseif b and b.kind == "Shelter" then b else nil
			if shelter then
				shelterDoorByCell[index(shelter.x, shelter.y)] = door
			end
		else
			table.insert(passageDoors, door)
		end
	end

	for _, cell in cells do
		local c = cellCenter(cell.x, cell.y)
		local depth = (cell.y - 1) / math.max(D - 1, 1)

		-- Floor
		local floorCf = CFrame.new(c.X, FLOOR_TOP - 0.5, c.Z)
		if not kitPiece("Floor", floorCf, floors) then
			local color = if cell.kind == "Shelter" then SHELTER_FLOOR else NEAR_FLOOR:Lerp(FAR_FLOOR, depth)
			part(floors, "Floor", Vector3.new(CS, 1, CS), floorCf, color)
		end

		-- North edge (or the outer north wall)
		local northCenter = Vector3.new(c.X, FLOOR_TOP, cell.y * CS)
		local nKind = edgeDoors[edgeKey(cell.x, cell.y, "N")]
		local north = cell.y < D and cells[index(cell.x, cell.y + 1)] or nil
		local nDoor = buildEdge(if nKind then doorsFolder else walls, northCenter, false, cell.open.N, nKind)
		track(nDoor, nKind, cell, north)

		-- East edge (or the outer east wall)
		local eastCenter = Vector3.new(c.X + CS / 2, FLOOR_TOP, c.Z)
		local eKind = edgeDoors[edgeKey(cell.x, cell.y, "E")]
		local east = cell.x < W and cells[index(cell.x + 1, cell.y)] or nil
		local eDoor = buildEdge(if eKind then doorsFolder else walls, eastCenter, true, cell.open.E, eKind)
		track(eDoor, eKind, cell, east)

		-- Outer walls on the west and south sides
		if cell.x == 1 then
			buildEdge(walls, Vector3.new(c.X - CS / 2, FLOOR_TOP, c.Z), true, false, nil)
		end
		if cell.y == 1 then
			buildEdge(walls, Vector3.new(c.X, FLOOR_TOP, 0), false, cell.open.S, nil)
		end

		-- Special rooms
		if cell.kind == "Shelter" then
			local anchor = part(
				props,
				"ShelterSign",
				Vector3.new(1, 1, 1),
				CFrame.new(c + Vector3.new(0, WH + 3, 0)),
				Color3.new()
			)
			anchor.Transparency = 1
			anchor.CanCollide = false
			anchor.CanQuery = false
			billboard(anchor, "🛡️ SHELTER", Color3.fromRGB(120, 255, 140), UDim2.fromOffset(200, 50))
		elseif cell.kind == "Elevator" then
			local opening = onlyOpening(cell) or "S"
			local back = WORLD_DIR[OPPOSITE[opening]]
			local pos = c + back * (CS / 2 - WT / 2 - 1.6) + Vector3.new(0, 5.6, 0)
			local box = part(
				props,
				"Elevator",
				Vector3.new(9, 11, 3),
				CFrame.lookAt(pos, Vector3.new(c.X, pos.Y, c.Z)),
				Color3.fromRGB(150, 155, 165)
			)
			box.Material = Enum.Material.Metal
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.LightInfluence = 0
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
			label.TextColor3 = Color3.fromRGB(120, 255, 160)
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.Text = "🛗\nSHORTCUT\nTO STATION"
			label.Parent = gui
			gui.Parent = box
			table.insert(elevatorButtons, box)
		else
			table.insert(normalCells, cell)
		end
	end

	local spawnCFrame = buildStation(model)
	buildFireCore(props)
	model.Parent = workspace

	return {
		model = model,
		cells = cells,
		normalCells = normalCells,
		passageDoors = passageDoors,
		shelterDoors = shelterDoors,
		elevatorButtons = elevatorButtons,
		spawnCFrame = spawnCFrame,
		xMin = -W * CS / 2,
		xMax = W * CS / 2,
		zMax = D * CS,
	}
end

-- Public API -----------------------------------------------------------------------------------

function MazeService.Build(): Maze
	MazeService.Destroy()
	local maze = build(generate())
	current = maze
	return maze
end

function MazeService.Destroy()
	if current then
		current.model:Destroy()
		current = nil
	end
end

function MazeService.Get(): Maze?
	return current
end

function MazeService.CellCenter(cell: Cell): Vector3
	return cellCenter(cell.x, cell.y)
end

-- 0 = next to the station, 1 = next to the fire core.
function MazeService.Depth(cell: Cell): number
	return (cell.y - 1) / math.max(D - 1, 1)
end

function MazeService.CellAt(position: Vector3): Cell?
	local maze = current
	if not maze then
		return nil
	end
	local x = math.floor(position.X / CS + W / 2) + 1
	local y = math.floor(position.Z / CS) + 1
	if x < 1 or x > W or y < 1 or y > D then
		return nil
	end
	return maze.cells[index(x, y)]
end

function MazeService.IsInStation(position: Vector3): boolean
	local B = Config.Base
	return position.Z < 0 and position.Z > -B.Depth - 5 and math.abs(position.X) < W * CS / 2 + B.SidePadding + 5
end

-- Inside a shelter room whose fire door is closed.
function MazeService.IsSheltered(position: Vector3): boolean
	local cell = MazeService.CellAt(position)
	if not cell or cell.kind ~= "Shelter" then
		return false
	end
	local door = shelterDoorByCell[index(cell.x, cell.y)]
	if not door then
		return false
	end
	return door:GetAttribute("Open") ~= true
end

return MazeService
