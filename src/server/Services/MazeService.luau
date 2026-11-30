--!strict
-- Generates a new maze (recursive backtracker + a few loops) and builds it out of parts,
-- styled by a Theme (see ReplicatedStorage.Shared.Themes).
--
-- Layout (top view):
--
--        +Z  ← fire core (waves start here)
--     ┌────────────────┐
--     │      maze      │   cells (1..Width) x (1..Depth)
--     └──────┐ ┌───────┘   entrance in the middle of row 1
--        fire station       Z < 0, players spawn here and drop off pets
--
-- Walls and floors can be replaced with real art: put Models named "Floor", "Wall" or
-- "WallDoorway" in ServerStorage.TileKit and they are used instead of the placeholders.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Themes = require(ReplicatedStorage.Shared.Themes)
local Atmosphere = require(script.Parent.Parent.Atmosphere)
local City = require(script.Parent.Parent.City)
local MazeProps = require(script.Parent.Parent.MazeProps)
local Station = require(script.Parent.Parent.Station)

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
	propSide: Dir?, -- wall with furniture against it (pets stand away from it)
}

export type Maze = {
	model: Model,
	theme: Themes.Theme,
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
local TRIM_HEIGHT = 1.2

local DOOR_COLOR = Color3.fromRGB(150, 105, 70)
local FIRE_DOOR_COLOR = Color3.fromRGB(190, 40, 40)
local SCORCHED = Color3.fromRGB(45, 35, 30)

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

local function depthOf(y: number): number
	return (y - 1) / math.max(D - 1, 1)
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

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Uses ServerStorage.TileKit.<name> if it exists, otherwise returns false (build the placeholder).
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

-- Point on the floor at the inner face of side `d` of a cell, looking into the room.
local function wallAnchor(cell: Cell, d: Dir): CFrame
	local c = cellCenter(cell.x, cell.y)
	local dir = WORLD_DIR[d]
	local p = c + dir * (CS / 2 - WT / 2)
	return CFrame.lookAt(p, p - dir)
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
type WallStyle = { color: Color3, material: Enum.Material, trim: Color3 }

-- A wall piece with a baseboard along the bottom on both sides.
local function wallPiece(parent: Instance, length: number, cf: CFrame, style: WallStyle)
	part(parent, "Wall", Vector3.new(length, WH, WT), cf * CFrame.new(0, WH / 2, 0), style.color, style.material)
	part(parent, "Trim", Vector3.new(length, TRIM_HEIGHT, WT + 0.3), cf * CFrame.new(0, TRIM_HEIGHT / 2, 0), style.trim)
end

local function buildEdge(
	parent: Instance,
	center: Vector3,
	rotated: boolean,
	open: boolean,
	door: EdgeDoor,
	style: WallStyle
): Model?
	local base = CFrame.new(center) * (if rotated then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity)
	local length = CS + WT

	if not open then
		if not kitPiece("Wall", base * CFrame.new(0, WH / 2, 0), parent) then
			wallPiece(parent, length, base, style)
		end
		return nil
	end

	if not kitPiece("WallDoorway", base * CFrame.new(0, WH / 2, 0), parent) then
		local segment = (length - DW) / 2
		local offset = DW / 2 + segment / 2
		wallPiece(parent, segment, base * CFrame.new(-offset, 0, 0), style)
		wallPiece(parent, segment, base * CFrame.new(offset, 0, 0), style)
		part(
			parent,
			"Lintel",
			Vector3.new(DW, WH - DH, WT),
			base * CFrame.new(0, DH + (WH - DH) / 2, 0),
			style.color,
			style.material
		)
		-- Door frame
		for _, x in { -DW / 2, DW / 2 } do
			part(parent, "Frame", Vector3.new(0.5, DH, WT + 0.4), base * CFrame.new(x, DH / 2, 0), style.trim)
		end
	end

	if not door then
		return nil
	end

	local isShelter = door == "Shelter"
	local model = Instance.new("Model")
	model.Name = if isShelter then "FireDoor" else "Door"
	local panel = part(
		model,
		"Panel",
		Vector3.new(DW - 0.6, DH - 0.1, 0.6),
		base * CFrame.new(0, DH / 2, 0),
		if isShelter then FIRE_DOOR_COLOR else DOOR_COLOR,
		if isShelter then Enum.Material.DiamondPlate else Enum.Material.Wood
	)
	local hinge =
		part(model, "Hinge", Vector3.new(0.4, DH, 0.4), base * CFrame.new(-(DW - 0.6) / 2, DH / 2, 0), DOOR_COLOR)
	hinge.Transparency = 1
	hinge.CanCollide = false
	-- Handle + window/sign, welded so they swing with the panel.
	local handle = part(
		model,
		"Handle",
		Vector3.new(0.3, 0.3, 1),
		panel.CFrame * CFrame.new((DW - 0.6) / 2 - 1, -0.6, 0),
		Color3.fromRGB(220, 200, 120),
		Enum.Material.Metal
	)
	handle.CanCollide = false
	handle.Anchored = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = panel
	weld.Part1 = handle
	weld.Parent = handle
	if isShelter then
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.LightInfluence = 0.3
			gui.PixelsPerStud = 30
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 0.35)
			label.Position = UDim2.fromScale(0, 0.12)
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.TextColor3 = Color3.fromRGB(255, 255, 255)
			label.TextStrokeTransparency = 0.3
			label.Text = "🛡️ FIRE DOOR\nKeep closed"
			label.Parent = gui
			gui.Parent = panel
		end
	end
	model.PrimaryPart = panel
	model:SetAttribute("IsShelter", isShelter)
	model:SetAttribute("StartsOpen", isShelter)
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

-- For every cell, the direction of the next step on the shortest way to the station.
local function exitDirections(cells: { Cell }): { [Cell]: Dir }
	local start = cells[index(ENTRANCE_X, 1)]
	local toward: { [Cell]: Dir } = { [start] = "S" }
	local queue = { start }
	local head = 1
	while head <= #queue do
		local cell = queue[head]
		head += 1
		for _, d in DIRS do
			local o = OFFSET[d]
			local nx, ny = cell.x + o[1], cell.y + o[2]
			if cell.open[d] and nx >= 1 and nx <= W and ny >= 1 and ny <= D then
				local n = cells[index(nx, ny)]
				if toward[n] == nil then
					toward[n] = OPPOSITE[d]
					table.insert(queue, n)
				end
			end
		end
	end
	return toward
end

local function buildFireCore(parent: Instance)
	local zMax = D * CS
	local core = part(
		parent,
		"FireCore",
		Vector3.new(W * CS + 8, 2, 24),
		CFrame.new(0, FLOOR_TOP, zMax + 12),
		Color3.fromRGB(255, 110, 30),
		Enum.Material.CrackedLava
	)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 120, 40)
	glow.Range = 60
	glow.Brightness = 3
	glow.Parent = core
	local embers = Instance.new("ParticleEmitter")
	embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 70, 20))
	embers.LightEmission = 1
	embers.Size = NumberSequence.new(0.5, 0)
	embers.Lifetime = NumberRange.new(3, 5)
	embers.Speed = NumberRange.new(6, 12)
	embers.SpreadAngle = Vector2.new(35, 35)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Acceleration = Vector3.new(0, 2, -4)
	embers.Rate = 60
	embers.Parent = core
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(50, 45, 45))
	smoke.Size = NumberSequence.new(10, 24)
	smoke.Transparency = NumberSequence.new(0.4, 1)
	smoke.Lifetime = NumberRange.new(5, 8)
	smoke.Speed = NumberRange.new(4, 8)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Rate = 8
	smoke.Parent = core
	for i = 1, W do
		local position = cellCenter(i, D) + Vector3.new(0, 2, CS / 2 + 10)
		local anchor = part(parent, "CoreFlame", Vector3.new(1, 1, 1), CFrame.new(position), Color3.new())
		anchor.Transparency = 1
		anchor.CanCollide = false
		local fire = Instance.new("Fire")
		fire.Size = 22
		fire.Heat = 22
		fire.Parent = anchor
	end
	-- A glowing wall behind the fire so the fire core reads from far away.
	local backdrop = part(
		parent,
		"FireGlow",
		Vector3.new(W * CS + 8, 30, 1),
		CFrame.new(0, 15, zMax + 24),
		Color3.fromRGB(255, 90, 20),
		Enum.Material.Neon
	)
	backdrop.Transparency = 0.35
	backdrop.CanCollide = false
end

local function build(cells: { Cell }, theme: Themes.Theme): Maze
	local model = Instance.new("Model")
	model.Name = "Maze"
	local function folder(name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = model
		return f
	end
	local floors = folder("Floors")
	local walls = folder("Walls")
	local doorsFolder = folder("Doors")
	local props = folder("Props")
	local decor = folder("Decor")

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

	local function styleAt(y: number): WallStyle
		local scorch = depthOf(y) ^ 2 * 0.65
		return {
			color = theme.wallColor:Lerp(SCORCHED, scorch),
			material = theme.wallMaterial,
			trim = theme.trimColor:Lerp(SCORCHED, scorch),
		}
	end

	local toward = exitDirections(cells)
	local start = cells[index(ENTRANCE_X, 1)]
	local TC = Config.Themes

	for _, cell in cells do
		local c = cellCenter(cell.x, cell.y)
		local depth = depthOf(cell.y)
		local style = styleAt(cell.y)

		-- Floor
		local floorCf = CFrame.new(c.X, FLOOR_TOP - 0.5, c.Z)
		if not kitPiece("Floor", floorCf, floors) then
			local color = if cell.kind == "Shelter"
				then theme.shelterFloor
				else theme.floorNear:Lerp(theme.floorFar, depth)
			local material = if cell.kind == "Shelter" then Enum.Material.Carpet else theme.floorMaterial
			part(floors, "Floor", Vector3.new(CS, 1, CS), floorCf, color, material)
		end

		-- North edge (or the outer north wall)
		local northCenter = Vector3.new(c.X, FLOOR_TOP, cell.y * CS)
		local nKind = edgeDoors[edgeKey(cell.x, cell.y, "N")]
		local north = cell.y < D and cells[index(cell.x, cell.y + 1)] or nil
		local nDoor = buildEdge(if nKind then doorsFolder else walls, northCenter, false, cell.open.N, nKind, style)
		track(nDoor, nKind, cell, north)

		-- East edge (or the outer east wall)
		local eastCenter = Vector3.new(c.X + CS / 2, FLOOR_TOP, c.Z)
		local eKind = edgeDoors[edgeKey(cell.x, cell.y, "E")]
		local east = cell.x < W and cells[index(cell.x + 1, cell.y)] or nil
		local eDoor = buildEdge(if eKind then doorsFolder else walls, eastCenter, true, cell.open.E, eKind, style)
		track(eDoor, eKind, cell, east)

		-- Outer walls on the west and south sides
		if cell.x == 1 then
			buildEdge(walls, Vector3.new(c.X - CS / 2, FLOOR_TOP, c.Z), true, false, nil, style)
		end
		if cell.y == 1 then
			buildEdge(walls, Vector3.new(c.X, FLOOR_TOP, 0), false, cell.open.S, nil, style)
		end

		-- Closed sides are free wall space for furniture and lamps.
		local closed: { Dir } = {}
		for _, d in DIRS do
			if not cell.open[d] then
				table.insert(closed, d)
			end
		end
		shuffle(closed)

		-- Special rooms
		if cell.kind == "Shelter" then
			local anchor = part(
				decor,
				"ShelterSign",
				Vector3.new(1, 1, 1),
				CFrame.new(c + Vector3.new(0, WH - 2.5, 0)), -- inside the room, under the roof
				Color3.new()
			)
			anchor.Transparency = 1
			anchor.CanCollide = false
			anchor.CanQuery = false
			billboard(anchor, "🛡️ SHELTER", Color3.fromRGB(120, 255, 140), UDim2.fromOffset(200, 50))
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(120, 255, 160)
			light.Range = 16
			light.Brightness = 1
			light.Parent = anchor
		elseif cell.kind == "Elevator" then
			local opening = onlyOpening(cell) or "S"
			local back = WORLD_DIR[OPPOSITE[opening]]
			local pos = c + back * (CS / 2 - WT / 2 - 1.6) + Vector3.new(0, 5.6, 0)
			local box = part(
				decor,
				"Elevator",
				Vector3.new(9, 11, 3),
				CFrame.lookAt(pos, Vector3.new(c.X, pos.Y, c.Z)),
				Color3.fromRGB(150, 155, 165),
				Enum.Material.Metal
			)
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
			-- Furniture against one closed wall (never in the entrance room).
			if cell ~= start and #closed > 0 and math.random() < TC.PropChance then
				local side = table.remove(closed, 1) :: Dir
				cell.propSide = side
				MazeProps.Build(theme.props[math.random(1, #theme.props)], props, wallAnchor(cell, side))
			end
		end

		-- Lamps on a checkerboard of rooms; deep ones flicker.
		if (cell.x + cell.y) % TC.LampEvery == 0 and #closed > 0 then
			MazeProps.Lamp(decor, wallAnchor(cell, closed[1]), theme.lampColor, depth >= TC.FlickerFromDepth)
		end

		-- EXIT signs at crossroads, above the doorway that leads toward the station.
		local exitDir = toward[cell]
		if exitDir and (cell == start or (openCount(cell) >= 3 and math.random() < TC.ExitSignChance)) then
			local dir = WORLD_DIR[exitDir]
			local p = c + dir * (CS / 2 - WT / 2 - 0.25) + Vector3.new(0, DH + (WH - DH) / 2, 0)
			MazeProps.ExitSign(decor, CFrame.lookAt(p, p - dir))
		end
	end

	local spawnCFrame = Station.Build(model, {
		width = W * CS + Config.Base.SidePadding * 2,
		depth = Config.Base.Depth,
		mazeHalf = W * CS / 2,
		wallHeight = WH,
		wallThickness = WT,
		floorTop = FLOOR_TOP,
	})
	buildFireCore(decor)
	if M.Roof then
		-- One slab over the whole maze, sitting just below the wall tops so no gaps show.
		-- CastShadow off: daylight still lights the rooms; the camera stays "indoors".
		local roof = part(
			model,
			"Roof",
			Vector3.new(W * CS + WT * 2, 1, D * CS + WT * 2),
			CFrame.new(0, WH + 0.4, D * CS / 2),
			theme.wallColor:Lerp(Color3.fromRGB(255, 255, 255), 0.35),
			theme.wallMaterial
		)
		roof.CastShadow = false
	end
	City.Build(model, theme, {
		mazeHalf = W * CS / 2,
		zMax = D * CS,
		wallHeight = WH,
		wallThickness = WT,
		streetHalf = W * CS / 2 + Config.Base.SidePadding,
	})
	model.Parent = workspace

	return {
		model = model,
		theme = theme,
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

-- Builds a new maze in the given theme (defaults to the first theme in Config.Themes.Order).
function MazeService.Build(theme: Themes.Theme?): Maze
	MazeService.Destroy()
	local chosen = theme or Themes[Config.Themes.Order[1]]
	local maze = build(generate(), chosen)
	Atmosphere.Apply(chosen)
	workspace:SetAttribute("ThemeName", `{chosen.icon} {chosen.name}`)
	workspace:SetAttribute("MazeLayout", MazeService.EncodeLayout(maze.cells))
	current = maze
	return maze
end

-- The maze for the client minimap, as one short string: two characters per cell
-- (index order = (y - 1) * Width + x): a hex digit of open sides (N=1, S=2, E=4, W=8)
-- and the room kind (n = normal, s = shelter, e = elevator).
function MazeService.EncodeLayout(cells: { Cell }): string
	local out = table.create(#cells)
	for i, cell in cells do
		local bits = (if cell.open.N then 1 else 0)
			+ (if cell.open.S then 2 else 0)
			+ (if cell.open.E then 4 else 0)
			+ (if cell.open.W then 8 else 0)
		local kind = if cell.kind == "Shelter" then "s" elseif cell.kind == "Elevator" then "e" else "n"
		out[i] = string.format("%x", bits) .. kind
	end
	return table.concat(out)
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

-- Where to stand in a room: the centre, moved away from the furniture wall if any.
function MazeService.SpawnPoint(cell: Cell): Vector3
	local centre = cellCenter(cell.x, cell.y)
	local side = cell.propSide
	if side then
		return centre - WORLD_DIR[side] * 3.5
	end
	return centre
end

-- 0 = next to the station, 1 = next to the fire core.
function MazeService.Depth(cell: Cell): number
	return depthOf(cell.y)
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
