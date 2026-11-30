--!strict
-- Everything in front of the burning building (Z < 0): a closed-off city street.
--
--   Z = 0 ........ building entrance (the maze starts here)
--   sidewalk
--   street ....... fire truck with its ladder up, pet ambulance, cones + police tape,
--                  and the glowing PET TRIAGE pad where rescued pets are dropped off
--   sidewalk ..... street lamps, trees
--   plaza ........ players spawn here
--   fire station . brick building with garage bays at the back
--
-- The whole area counts as "the station" for gameplay (MazeService.IsInStation).

local Station = {}

export type Options = {
	width: number, -- total width including side padding
	depth: number, -- Config.Base.Depth
	mazeHalf: number, -- half the maze width
	wallHeight: number,
	wallThickness: number,
	floorTop: number,
}

local BRICK = Color3.fromRGB(165, 55, 45)
local TRIM = Color3.fromRGB(235, 230, 220)
local RED = Color3.fromRGB(210, 35, 35)
local CHROME = Color3.fromRGB(210, 215, 220)
local BLACK = Color3.fromRGB(25, 25, 28)
local ASPHALT = Color3.fromRGB(55, 57, 62)
local SIDEWALK = Color3.fromRGB(175, 172, 165)

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function deco(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, size, cf, color, material)
	p.CanCollide = false
	p.CanQuery = false
	return p
end

local function sign(target: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0
	gui.PixelsPerStud = 30
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.4
	label.Text = text
	label.Parent = gui
	gui.Parent = target
end

local function billboard(parent: BasePart, text: string, color: Color3, size: UDim2, offset: Vector3)
	local gui = Instance.new("BillboardGui")
	gui.Size = size
	gui.StudsOffset = offset
	gui.MaxDistance = 140
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	gui.Parent = parent
end

local function light(parent: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = parent
end

local function wheels(model: Model, cf: CFrame, zs: { number }, halfWidth: number)
	for _, z in zs do
		for _, x in { -halfWidth, halfWidth } do
			local wheel =
				part(model, Vector3.new(1.3, 3.2, 3.2), cf * CFrame.new(x, 1.6, z), BLACK, Enum.Material.Rubber)
			wheel.Shape = Enum.PartType.Cylinder -- cylinders already point along X (the axle)
			local hub =
				part(model, Vector3.new(1.35, 1.4, 1.4), cf * CFrame.new(x, 1.6, z), CHROME, Enum.Material.Metal)
			hub.Shape = Enum.PartType.Cylinder
		end
	end
end

local function roofLights(model: Model, cf: CFrame)
	local red = part(
		model,
		Vector3.new(1.6, 0.6, 0.8),
		cf * CFrame.new(-1.8, 0, 0),
		Color3.fromRGB(255, 40, 40),
		Enum.Material.Neon
	)
	local blue = part(
		model,
		Vector3.new(1.6, 0.6, 0.8),
		cf * CFrame.new(1.8, 0, 0),
		Color3.fromRGB(60, 120, 255),
		Enum.Material.Neon
	)
	light(red, red.Color, 16, 2)
	light(blue, blue.Color, 16, 2)
end

-- Fire truck pointing toward local +Z, centred on `cf` (floor level).
-- With `ladderUp`, the ladder is raised toward the front (+Z).
local function fireTruck(parent: Instance, cf: CFrame, ladderUp: boolean)
	local truck = Instance.new("Model")
	truck.Name = "FireTruck"
	truck.Parent = parent
	part(truck, Vector3.new(8, 1, 20), cf * CFrame.new(0, 2.2, 0), BLACK, Enum.Material.Metal)
	part(truck, Vector3.new(8, 6, 6), cf * CFrame.new(0, 5.6, 7), RED, Enum.Material.Metal)
	part(truck, Vector3.new(7.6, 2.6, 0.2), cf * CFrame.new(0, 6.8, 10.05), BLACK, Enum.Material.Glass).Transparency =
		0.2
	part(truck, Vector3.new(8, 5, 13.6), cf * CFrame.new(0, 5.2, -3.2), RED, Enum.Material.Metal)
	for _, x in { -4.05, 4.05 } do
		part(truck, Vector3.new(0.12, 0.5, 19.6), cf * CFrame.new(x, 4, 0), TRIM)
		for i = 0, 2 do
			part(
				truck,
				Vector3.new(0.1, 2.4, 3.6),
				cf * CFrame.new(x, 6.2, -7.5 + i * 4.2),
				RED:Lerp(BLACK, 0.25),
				Enum.Material.DiamondPlate
			)
		end
	end
	wheels(truck, cf, { 6.5, -4, -7.5 }, 4.1)
	-- Ladder: lying on the roof, or raised 50 degrees toward the front.
	local base = cf * CFrame.new(0, 8.3, -9)
	local length = if ladderUp then 28 else 17
	if ladderUp then
		base *= CFrame.Angles(math.rad(-50), 0, 0)
		part(truck, Vector3.new(2, 1.5, 2), cf * CFrame.new(0, 8.3, -9), CHROME, Enum.Material.Metal)
	end
	for _, x in { -1.3, 1.3 } do
		part(truck, Vector3.new(0.3, 0.3, length), base * CFrame.new(x, 0, length / 2), CHROME, Enum.Material.Metal)
	end
	for z = 0.8, length - 0.5, 1.5 do
		part(truck, Vector3.new(2.6, 0.2, 0.2), base * CFrame.new(0, 0, z), CHROME, Enum.Material.Metal)
	end
	for _, x in { -2.8, 2.8 } do
		local head = part(
			truck,
			Vector3.new(1.2, 0.8, 0.2),
			cf * CFrame.new(x, 3.6, 10.1),
			Color3.fromRGB(255, 240, 180),
			Enum.Material.Neon
		)
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Range = 30
		spot.Brightness = 2
		spot.Angle = 60
		spot.Parent = head
	end
	part(truck, Vector3.new(8.4, 0.8, 0.6), cf * CFrame.new(0, 2.2, 10.2), CHROME, Enum.Material.Metal)
	roofLights(truck, cf * CFrame.new(0, 8.9, 8))
end

-- White pet ambulance with a red stripe, pointing toward local +Z.
local function ambulance(parent: Instance, cf: CFrame)
	local van = Instance.new("Model")
	van.Name = "PetAmbulance"
	van.Parent = parent
	local white = Color3.fromRGB(245, 245, 245)
	part(van, Vector3.new(7.5, 7, 11), cf * CFrame.new(0, 5, -2.5), white, Enum.Material.Metal)
	part(van, Vector3.new(7.5, 4.5, 5), cf * CFrame.new(0, 3.8, 5.5), white, Enum.Material.Metal)
	part(van, Vector3.new(7.1, 2, 0.2), cf * CFrame.new(0, 4.9, 8.05), BLACK, Enum.Material.Glass).Transparency = 0.2
	for _, x in { -3.8, 3.8 } do
		local stripe = part(van, Vector3.new(0.1, 1.2, 15.5), cf * CFrame.new(x, 4, 0), RED)
		stripe.CanCollide = false
		local board = part(van, Vector3.new(0.1, 3, 8), cf * CFrame.new(x, 6.6, -2.5), white)
		board.CanCollide = false
		sign(board, if x < 0 then Enum.NormalId.Left else Enum.NormalId.Right, "🐾 PET RESCUE", RED)
	end
	wheels(van, cf, { 5, -6 }, 3.8)
	roofLights(van, cf * CFrame.new(0, 8.8, 2))
end

local function streetLamp(parent: Instance, position: Vector3, facing: number)
	local pole = part(
		parent,
		Vector3.new(0.6, 16, 0.6),
		CFrame.new(position + Vector3.new(0, 8, 0)),
		Color3.fromRGB(50, 55, 60),
		Enum.Material.Metal
	)
	pole.Name = "StreetLamp"
	part(
		parent,
		Vector3.new(0.4, 0.4, 4),
		CFrame.new(position + Vector3.new(0, 15.8, 2 * facing)),
		Color3.fromRGB(50, 55, 60),
		Enum.Material.Metal
	)
	local bulb = deco(
		parent,
		Vector3.new(1.6, 0.5, 1.6),
		CFrame.new(position + Vector3.new(0, 15.4, 3.8 * facing)),
		Color3.fromRGB(255, 230, 170),
		Enum.Material.Neon
	)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Color = bulb.Color
	spot.Range = 26
	spot.Angle = 90
	spot.Brightness = 2
	spot.Parent = bulb
end

local function tree(parent: Instance, position: Vector3)
	part(
		parent,
		Vector3.new(4, 1, 4),
		CFrame.new(position + Vector3.new(0, 0.5, 0)),
		Color3.fromRGB(120, 115, 105),
		Enum.Material.Concrete
	)
	part(
		parent,
		Vector3.new(0.9, 7, 0.9),
		CFrame.new(position + Vector3.new(0, 4, 0)),
		Color3.fromRGB(105, 75, 50),
		Enum.Material.Wood
	)
	local green = Color3.fromRGB(70, 140, 70)
	for i, offset in { Vector3.new(0, 8.5, 0), Vector3.new(1.5, 7.5, 0.8), Vector3.new(-1.3, 7.8, -0.9) } do
		local leaves = deco(
			parent,
			Vector3.one * (5.5 - i * 0.6),
			CFrame.new(position + offset),
			green:Lerp(Color3.new(0, 0, 0), i * 0.07),
			Enum.Material.LeafyGrass
		)
		leaves.Shape = Enum.PartType.Ball
	end
end

local function cone(parent: Instance, position: Vector3)
	local c = deco(
		parent,
		Vector3.new(1.4, 0.2, 1.4),
		CFrame.new(position + Vector3.new(0, 0.1, 0)),
		Color3.fromRGB(255, 120, 20)
	)
	c.CanCollide = true
	local body = deco(
		parent,
		Vector3.new(2, 0.9, 0.9),
		CFrame.new(position + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(255, 120, 20)
	)
	body.Shape = Enum.PartType.Cylinder
	deco(
		parent,
		Vector3.new(0.3, 0.95, 0.95),
		CFrame.new(position + Vector3.new(0, 1.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(245, 245, 245)
	).Shape =
		Enum.PartType.Cylinder
end

-- Police tape across the street between two posts.
local function tape(parent: Instance, x: number, z1: number, z2: number)
	for _, z in { z1, z2 } do
		part(parent, Vector3.new(0.5, 4, 0.5), CFrame.new(x, 2, z), Color3.fromRGB(240, 240, 240), Enum.Material.Metal)
	end
	local length = math.abs(z2 - z1)
	local strip = deco(
		parent,
		Vector3.new(0.05, 0.5, length),
		CFrame.new(x, 3.4, (z1 + z2) / 2),
		Color3.fromRGB(255, 220, 30),
		Enum.Material.Fabric
	)
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		sign(strip, face, "FIRE LINE  •  DO NOT CROSS  •  FIRE LINE  •  DO NOT CROSS", Color3.fromRGB(20, 20, 20))
	end
	-- A low invisible barrier so nobody wanders off the street.
	local wall = part(parent, Vector3.new(1, 12, length), CFrame.new(x, 6, (z1 + z2) / 2), Color3.new())
	wall.Transparency = 1
end

function Station.Build(parent: Instance, o: Options): CFrame
	local folder = Instance.new("Folder")
	folder.Name = "Street"
	folder.Parent = parent

	local half = o.width / 2
	local top = o.floorTop
	local wt = o.wallThickness

	-- Street layout (Z values, all negative)
	local walkNear = 4 -- sidewalk in front of the burning building
	local road = 22
	local walkFar = 6
	local roadNear, roadFar = -walkNear, -(walkNear + road)
	local roadMid = (roadNear + roadFar) / 2
	local plazaStart = roadFar - walkFar

	-- Ground layers
	part(
		folder,
		Vector3.new(o.width, 1, o.depth),
		CFrame.new(0, top - 0.5, -o.depth / 2),
		Color3.fromRGB(150, 148, 142),
		Enum.Material.Pavement
	)
	part(
		folder,
		Vector3.new(o.width, 0.4, walkNear),
		CFrame.new(0, top + 0.2, -walkNear / 2),
		SIDEWALK,
		Enum.Material.Concrete
	)
	part(folder, Vector3.new(o.width, 0.2, road), CFrame.new(0, top + 0.05, roadMid), ASPHALT, Enum.Material.Asphalt)
	part(
		folder,
		Vector3.new(o.width, 0.4, walkFar),
		CFrame.new(0, top + 0.2, roadFar - walkFar / 2),
		SIDEWALK,
		Enum.Material.Concrete
	)
	-- Lane dashes and a crosswalk in front of the entrance
	for x = -half + 6, half - 6, 12 do
		if math.abs(x) > 14 then
			deco(folder, Vector3.new(6, 0.05, 0.6), CFrame.new(x, top + 0.17, roadMid), Color3.fromRGB(240, 220, 120))
		end
	end
	for x = -12, 12, 3 do
		deco(
			folder,
			Vector3.new(1.6, 0.05, road - 2),
			CFrame.new(x, top + 0.17, roadMid),
			Color3.fromRGB(240, 240, 240)
		)
	end

	-- Closed street: tape + cones at both ends
	for _, side in { -1, 1 } do
		local x = side * (half - 4)
		tape(folder, x, roadNear - 0.5, roadFar + 0.5)
		for z = roadNear - 3, roadFar + 3, -5 do
			cone(folder, Vector3.new(x - side * 5, top, z))
		end
	end

	-- Emergency vehicles
	fireTruck(folder, CFrame.new(-o.mazeHalf * 0.55, top, roadMid), true)
	ambulance(folder, CFrame.new(o.mazeHalf * 0.55, top, roadMid) * CFrame.Angles(0, math.rad(180), 0))

	-- PET TRIAGE pad in the middle of the crosswalk (drop-off works anywhere out here,
	-- but this is where the eye goes).
	local padZ = roadMid
	local pad = deco(
		folder,
		Vector3.new(0.3, 14, 14),
		CFrame.new(0, top + 0.25, padZ) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(255, 200, 60),
		Enum.Material.Neon
	)
	pad.Name = "DropOffPad"
	pad.Shape = Enum.PartType.Cylinder
	pad.Transparency = 0.45
	local inner = deco(
		folder,
		Vector3.new(0.32, 10.5, 10.5),
		CFrame.new(0, top + 0.26, padZ) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(70, 160, 90),
		Enum.Material.Fabric
	)
	inner.Shape = Enum.PartType.Cylinder
	billboard(
		pad,
		"🐾 PET TRIAGE\nBring rescued pets here!",
		Color3.fromRGB(255, 230, 120),
		UDim2.fromOffset(280, 80),
		Vector3.new(0, 7, 0)
	)
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 220, 90))
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(0.6, 0)
	sparkle.Lifetime = NumberRange.new(1, 1.6)
	sparkle.Speed = NumberRange.new(2, 4)
	sparkle.SpreadAngle = Vector2.new(20, 20)
	sparkle.EmissionDirection = Enum.NormalId.Right -- tipped cylinder: +X points up
	sparkle.Rate = 12
	sparkle.Parent = pad
	-- Pet carriers around the pad
	for i = 0, 5 do
		local angle = math.rad(i * 60 + 30)
		local p = Vector3.new(math.cos(angle) * 9.5, top + 0.9, padZ + math.sin(angle) * 9.5)
		local carrier = part(
			folder,
			Vector3.new(2.4, 1.6, 1.6),
			CFrame.lookAt(p, Vector3.new(0, p.Y, padZ)),
			Color3.fromRGB(80, 160, 220),
			Enum.Material.Plastic
		)
		deco(
			folder,
			Vector3.new(1.6, 1.1, 0.1),
			carrier.CFrame * CFrame.new(0, 0, -0.82),
			Color3.fromRGB(40, 40, 45),
			Enum.Material.DiamondPlate
		)
	end

	-- Street lamps and trees
	for x = -half + 16, half - 16, 36 do
		streetLamp(folder, Vector3.new(x, top + 0.4, -walkNear + 1), 1)
		streetLamp(folder, Vector3.new(x + 18, top + 0.4, roadFar - walkFar + 1.5), 1)
		tree(folder, Vector3.new(x, top + 0.4, roadFar - walkFar / 2))
	end
	-- Fire hydrants on the near sidewalk
	for _, x in { -o.mazeHalf * 0.3, o.mazeHalf * 0.3 } do
		local body = part(
			folder,
			Vector3.new(2.6, 1.6, 1.6),
			CFrame.new(x, top + 1.7, -walkNear / 2) * CFrame.Angles(0, 0, math.rad(90)),
			RED,
			Enum.Material.Metal
		)
		body.Shape = Enum.PartType.Cylinder
		local cap =
			part(folder, Vector3.new(1.4, 1.4, 1.4), CFrame.new(x, top + 3.1, -walkNear / 2), RED, Enum.Material.Metal)
		cap.Shape = Enum.PartType.Ball
	end

	-- Fire station building at the back (garage bays facing the street)
	local buildingDepth = math.min(22, o.depth * 0.3)
	local back = -o.depth
	local front = back + buildingDepth
	local bw = math.min(64, o.width - 8)
	local bh = 20
	local bayWidth, bayHeight = 16, 12
	local roof = part(
		folder,
		Vector3.new(bw + 2, 1.2, buildingDepth + 2),
		CFrame.new(0, bh + 0.6, back + buildingDepth / 2),
		TRIM,
		Enum.Material.Concrete
	)
	roof.Name = "Roof"
	for _, x in { -bw / 2, bw / 2 } do
		part(
			folder,
			Vector3.new(wt, bh, buildingDepth),
			CFrame.new(x, bh / 2, back + buildingDepth / 2),
			BRICK,
			Enum.Material.Brick
		)
	end
	part(folder, Vector3.new(bw, bh, wt), CFrame.new(0, bh / 2, back), BRICK, Enum.Material.Brick)
	local bayCenters = { -bw / 4, bw / 4 }
	local edges = {
		-bw / 2,
		bayCenters[1] - bayWidth / 2,
		bayCenters[1] + bayWidth / 2,
		bayCenters[2] - bayWidth / 2,
		bayCenters[2] + bayWidth / 2,
		bw / 2,
	}
	for i = 1, #edges, 2 do
		local a, b = edges[i], edges[i + 1]
		part(
			folder,
			Vector3.new(b - a, bayHeight, wt),
			CFrame.new((a + b) / 2, bayHeight / 2, front),
			BRICK,
			Enum.Material.Brick
		)
	end
	part(
		folder,
		Vector3.new(bw, bh - bayHeight, wt),
		CFrame.new(0, bayHeight + (bh - bayHeight) / 2, front),
		BRICK,
		Enum.Material.Brick
	)
	local signBoard =
		deco(folder, Vector3.new(bw * 0.6, 4.5, 0.4), CFrame.new(0, bayHeight + 4, front + wt / 2 + 0.25), TRIM)
	sign(signBoard, Enum.NormalId.Back, "🚒 FIRE STATION 🚒", RED)
	for _, x in bayCenters do
		deco(
			folder,
			Vector3.new(bayWidth, 0.1, buildingDepth - wt),
			CFrame.new(x, top + 0.05, back + buildingDepth / 2),
			Color3.fromRGB(95, 95, 100),
			Enum.Material.Concrete
		)
		local lamp = deco(
			folder,
			Vector3.new(4, 0.4, 4),
			CFrame.new(x, bh - 0.4, back + buildingDepth / 2),
			Color3.fromRGB(255, 245, 220),
			Enum.Material.Neon
		)
		light(lamp, lamp.Color, 24, 1.5)
	end
	fireTruck(folder, CFrame.new(bayCenters[1], top, back + buildingDepth / 2 + 1), false)
	local board = deco(
		folder,
		Vector3.new(12, 6, 0.4),
		CFrame.new(bayCenters[2], 6, back + wt / 2 + 0.3),
		Color3.fromRGB(40, 45, 60)
	)
	sign(
		board,
		Enum.NormalId.Back,
		"🧯 Extinguishers refill here\n🛒 Spend coins in the SHOP",
		Color3.fromRGB(255, 230, 120)
	)
	for i = -2, 2 do
		local tank = part(
			folder,
			Vector3.new(2.2, 1, 1),
			CFrame.new(bayCenters[2] + i * 2, 1.2, back + 1.6) * CFrame.Angles(0, 0, math.rad(90)),
			RED,
			Enum.Material.Metal
		)
		tank.Shape = Enum.PartType.Cylinder
	end

	-- Side buildings close the street off (tall walls with windows; the skyline continues beyond).
	for _, side in { -1, 1 } do
		local x = side * (half + 6)
		local block = part(
			folder,
			Vector3.new(12, 46, o.depth + 12),
			CFrame.new(x, 23, -o.depth / 2 + 6),
			Color3.fromRGB(120, 110, 105),
			Enum.Material.Concrete
		)
		block.Name = "SideBuilding"
		for y = 8, 40, 8 do
			for z = -o.depth + 6, -4, 10 do
				local lit = math.random() < 0.5
				deco(
					folder,
					Vector3.new(0.2, 4, 5),
					CFrame.new(x - side * 6.05, y, z),
					if lit then Color3.fromRGB(255, 225, 150) else Color3.fromRGB(40, 50, 70),
					if lit then Enum.Material.Neon else Enum.Material.Glass
				)
			end
		end
	end
	-- Walls between the street and the neighbouring lots, beside the building entrance.
	local gap = half - o.mazeHalf
	if gap > 0 then
		for _, side in { -1, 1 } do
			part(
				folder,
				Vector3.new(gap + 12, o.wallHeight + 6, wt),
				CFrame.new(side * (o.mazeHalf + (gap + 12) / 2), (o.wallHeight + 6) / 2, 0),
				Color3.fromRGB(130, 120, 110),
				Enum.Material.Brick
			)
		end
	end
	-- Back fence behind the station
	part(folder, Vector3.new(o.width + 24, 14, wt), CFrame.new(0, 7, back), BRICK, Enum.Material.Brick)

	-- Our own spawn on the plaza. Any other SpawnLocation (like the Baseplate template's
	-- white pad, which would sit in the middle of the street) is removed for this session.
	-- This runs in the live game only; the saved place file is not changed.
	for _, d in workspace:GetDescendants() do
		if d:IsA("SpawnLocation") and d.Name ~= "StationSpawn" then
			d:Destroy()
		end
	end
	local spawnZ = (plazaStart + front) / 2
	local spawnCf = CFrame.new(0, top + 0.5, spawnZ)
	local existing = workspace:FindFirstChild("StationSpawn")
	if existing and existing:IsA("BasePart") then
		existing.CFrame = spawnCf
	else
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "StationSpawn"
		spawn.Anchored = true
		spawn.Size = Vector3.new(14, 1, 14)
		spawn.CFrame = spawnCf
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Color = Color3.fromRGB(255, 200, 60)
		spawn.Material = Enum.Material.Neon
		spawn.Transparency = 0.7
		spawn.CanCollide = false
		spawn.Parent = workspace
	end
	return spawnCf + Vector3.new(0, 3, 0)
end

return Station
