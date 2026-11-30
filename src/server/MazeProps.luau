--!strict
-- Furniture and decorations built from parts (no uploaded assets needed).
--
-- Every builder gets `cf`: a point on the floor at the inner face of a wall, with
-- LookVector pointing INTO the room. Local axes: X = along the wall, Y = up,
-- -Z = away from the wall. Props stay within ~8 studs wide and ~5.5 studs deep so
-- corridors and doorways stay clear.

local CollectionService = game:GetService("CollectionService")

local MazeProps = {}

type Builder = (parent: Instance, cf: CFrame) -> ()

local WOOD = Color3.fromRGB(150, 105, 70)
local DARK_WOOD = Color3.fromRGB(95, 65, 45)
local FABRIC_COLORS = {
	Color3.fromRGB(70, 110, 170),
	Color3.fromRGB(90, 150, 100),
	Color3.fromRGB(180, 80, 70),
	Color3.fromRGB(200, 160, 80),
}
local BOOK_COLORS = {
	Color3.fromRGB(190, 60, 50),
	Color3.fromRGB(50, 100, 180),
	Color3.fromRGB(60, 150, 80),
	Color3.fromRGB(230, 190, 60),
	Color3.fromRGB(130, 70, 160),
	Color3.fromRGB(235, 235, 225),
}

local function pick<T>(list: { T }): T
	return list[math.random(1, #list)]
end

local function box(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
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

-- Upright cylinder (Roblox cylinders point along X, so tip it up).
local function cylinder(
	parent: Instance,
	height: number,
	diameter: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p =
		box(parent, Vector3.new(height, diameter, diameter), cf * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent: Instance, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = box(parent, Vector3.one * diameter, cf, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function surfaceText(part: BasePart, text: string, textColor: Color3, background: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = if background then 0 else 1
	label.BackgroundColor3 = background or Color3.new()
	label.TextColor3 = textColor
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local Builders: { [string]: Builder } = {}

-- Apartment ---------------------------------------------------------------------------

function Builders.Sofa(parent, cf)
	local m = model(parent, "Sofa")
	local color = pick(FABRIC_COLORS)
	box(m, Vector3.new(7, 1.2, 3.2), cf * CFrame.new(0, 1, -2), color, Enum.Material.Fabric)
	box(m, Vector3.new(7, 2.8, 0.9), cf * CFrame.new(0, 1.9, -0.75), color, Enum.Material.Fabric)
	for _, x in { -3.55, 3.55 } do
		box(m, Vector3.new(0.9, 1.9, 3.2), cf * CFrame.new(x, 1.35, -2), color, Enum.Material.Fabric)
	end
	for _, x in { -1.7, 1.7 } do
		box(
			m,
			Vector3.new(3.2, 0.45, 2.6),
			cf * CFrame.new(x, 1.8, -2.2),
			color:Lerp(Color3.new(1, 1, 1), 0.15),
			Enum.Material.Fabric
		)
	end
	box(m, Vector3.new(7.2, 0.4, 3.2), cf * CFrame.new(0, 0.2, -2), DARK_WOOD, Enum.Material.Wood)
end

function Builders.Bookshelf(parent, cf)
	local m = model(parent, "Bookshelf")
	box(m, Vector3.new(6, 8, 0.3), cf * CFrame.new(0, 4, -0.35), DARK_WOOD, Enum.Material.Wood)
	for _, x in { -2.85, 2.85 } do
		box(m, Vector3.new(0.3, 8, 1.6), cf * CFrame.new(x, 4, -1), WOOD, Enum.Material.Wood)
	end
	box(m, Vector3.new(6, 0.3, 1.6), cf * CFrame.new(0, 7.85, -1), WOOD, Enum.Material.Wood)
	for _, y in { 0.3, 2.8, 5.3 } do
		box(m, Vector3.new(5.4, 0.25, 1.5), cf * CFrame.new(0, y, -1), WOOD, Enum.Material.Wood)
		local x = -2.5
		while x < 2.2 do
			local w = 0.3 + math.random() * 0.3
			local h = 1.4 + math.random() * 0.7
			if math.random() < 0.85 then
				box(m, Vector3.new(w, h, 1.1), cf * CFrame.new(x + w / 2, y + 0.125 + h / 2, -1.05), pick(BOOK_COLORS))
			end
			x += w + 0.05
		end
	end
end

function Builders.Table(parent, cf)
	local m = model(parent, "Table")
	box(m, Vector3.new(5, 0.3, 3), cf * CFrame.new(0, 2.8, -3.5), WOOD, Enum.Material.Wood)
	for _, x in { -2.2, 2.2 } do
		for _, z in { -2.3, -4.7 } do
			box(m, Vector3.new(0.3, 2.65, 0.3), cf * CFrame.new(x, 1.33, z), DARK_WOOD, Enum.Material.Wood)
		end
	end
	cylinder(m, 1, 0.6, cf * CFrame.new(0.8, 3.45, -3.4), Color3.fromRGB(240, 240, 240), Enum.Material.Glass)
	ball(m, 0.9, cf * CFrame.new(0.8, 4.2, -3.4), Color3.fromRGB(230, 90, 120), Enum.Material.Fabric)
end

function Builders.Plant(parent, cf)
	local m = model(parent, "Plant")
	local x = (math.random() - 0.5) * 6
	cylinder(m, 1.8, 1.8, cf * CFrame.new(x, 0.9, -1.4), Color3.fromRGB(180, 100, 70), Enum.Material.Slate)
	local green = Color3.fromRGB(70, 150, 70)
	ball(m, 2.4, cf * CFrame.new(x, 2.8, -1.4), green, Enum.Material.Grass)
	ball(m, 1.8, cf * CFrame.new(x + 0.7, 3.8, -1.2), green:Lerp(Color3.new(1, 1, 0), 0.15), Enum.Material.Grass)
	ball(m, 1.6, cf * CFrame.new(x - 0.6, 3.6, -1.7), green:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Grass)
end

function Builders.TV(parent, cf)
	local m = model(parent, "TV")
	box(m, Vector3.new(6, 2, 1.8), cf * CFrame.new(0, 1, -1.1), DARK_WOOD, Enum.Material.Wood)
	box(m, Vector3.new(5.6, 3.2, 0.3), cf * CFrame.new(0, 4, -0.6), Color3.fromRGB(20, 20, 24))
	local screen = box(
		m,
		Vector3.new(5.2, 2.8, 0.05),
		cf * CFrame.new(0, 4, -0.78),
		Color3.fromRGB(40, 70, 130),
		Enum.Material.Neon
	)
	screen.Transparency = 0.25
	surfaceText(screen, "📺 FIRE DRILL TODAY!", Color3.fromRGB(255, 255, 255))
end

-- School --------------------------------------------------------------------------------

function Builders.Desks(parent, cf)
	local m = model(parent, "Desks")
	for _, x in { -2.6, 2.6 } do
		box(
			m,
			Vector3.new(3.6, 0.25, 2.2),
			cf * CFrame.new(x, 2.6, -2.2),
			Color3.fromRGB(205, 170, 120),
			Enum.Material.Wood
		)
		for _, dx in { -1.6, 1.6 } do
			for _, z in { -1.3, -3.1 } do
				box(
					m,
					Vector3.new(0.2, 2.5, 0.2),
					cf * CFrame.new(x + dx, 1.25, z),
					Color3.fromRGB(80, 80, 90),
					Enum.Material.Metal
				)
			end
		end
		local chairColor = pick(FABRIC_COLORS)
		box(m, Vector3.new(1.8, 0.2, 1.8), cf * CFrame.new(x, 1.6, -4.3), chairColor)
		box(m, Vector3.new(1.8, 1.8, 0.2), cf * CFrame.new(x, 2.6, -5.15), chairColor)
		box(
			m,
			Vector3.new(1.4, 1.5, 1.4),
			cf * CFrame.new(x, 0.75, -4.3),
			Color3.fromRGB(80, 80, 90),
			Enum.Material.Metal
		).Transparency =
			0.6
	end
end

function Builders.Lockers(parent, cf)
	local m = model(parent, "Lockers")
	local color = pick({ Color3.fromRGB(60, 110, 180), Color3.fromRGB(200, 80, 60), Color3.fromRGB(70, 150, 110) })
	for i = -1, 1 do
		local x = i * 2
		box(m, Vector3.new(1.9, 7, 1.6), cf * CFrame.new(x, 3.5, -0.9), color, Enum.Material.Metal)
		for v = 0, 2 do
			box(m, Vector3.new(1.2, 0.12, 0.05), cf * CFrame.new(x, 6.2 - v * 0.3, -1.72), Color3.fromRGB(30, 30, 35))
		end
		box(
			m,
			Vector3.new(0.15, 0.6, 0.12),
			cf * CFrame.new(x + 0.6, 3.6, -1.75),
			Color3.fromRGB(200, 200, 205),
			Enum.Material.Metal
		)
	end
end

function Builders.Chalkboard(parent, cf)
	local m = model(parent, "Chalkboard")
	local board =
		box(m, Vector3.new(8, 4, 0.25), cf * CFrame.new(0, 5.2, -0.2), Color3.fromRGB(40, 75, 55), Enum.Material.Slate)
	surfaceText(board, "🔥 Get out, stay out!\n📞 Call for help", Color3.fromRGB(240, 240, 230))
	for _, y in { 3.1, 7.3 } do
		box(m, Vector3.new(8.4, 0.3, 0.45), cf * CFrame.new(0, y, -0.25), WOOD, Enum.Material.Wood)
	end
	for _, x in { -4.1, 4.1 } do
		box(m, Vector3.new(0.3, 4.5, 0.45), cf * CFrame.new(x, 5.2, -0.25), WOOD, Enum.Material.Wood)
	end
	Builders.Desks(parent, cf * CFrame.new(0, 0, -1.2))
end

-- Hospital -----------------------------------------------------------------------------

function Builders.Bed(parent, cf)
	local m = model(parent, "Bed")
	local metal = Color3.fromRGB(200, 205, 210)
	box(m, Vector3.new(7, 1, 3.6), cf * CFrame.new(0, 1, -2.1), metal, Enum.Material.Metal)
	for _, x in { -3.2, 3.2 } do
		for _, z in { -0.5, -3.7 } do
			box(
				m,
				Vector3.new(0.25, 0.6, 0.25),
				cf * CFrame.new(x, 0.3, z),
				Color3.fromRGB(70, 70, 75),
				Enum.Material.Metal
			)
		end
	end
	box(
		m,
		Vector3.new(6.8, 0.6, 3.4),
		cf * CFrame.new(0, 1.8, -2.1),
		Color3.fromRGB(245, 245, 245),
		Enum.Material.Fabric
	)
	box(m, Vector3.new(4.4, 0.7, 3.5), cf * CFrame.new(1.2, 1.85, -2.1), pick(FABRIC_COLORS), Enum.Material.Fabric)
	box(
		m,
		Vector3.new(1.5, 0.5, 2.6),
		cf * CFrame.new(-2.5, 2.35, -2.1),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.Fabric
	)
	box(m, Vector3.new(0.3, 2.8, 3.6), cf * CFrame.new(-3.5, 1.9, -2.1), metal, Enum.Material.Metal)
	-- IV stand
	cylinder(m, 6, 0.2, cf * CFrame.new(-4.3, 3, -4.3), metal, Enum.Material.Metal)
	box(
		m,
		Vector3.new(0.6, 0.9, 0.3),
		cf * CFrame.new(-4.3, 5.6, -4.3),
		Color3.fromRGB(200, 230, 255),
		Enum.Material.Glass
	).Transparency =
		0.3
end

function Builders.Cabinet(parent, cf)
	local m = model(parent, "Cabinet")
	box(m, Vector3.new(4.5, 5.5, 1.8), cf * CFrame.new(0, 2.75, -1), Color3.fromRGB(240, 240, 240), Enum.Material.Metal)
	local red = Color3.fromRGB(220, 40, 40)
	box(m, Vector3.new(0.45, 1.6, 0.06), cf * CFrame.new(0, 3.9, -1.93), red, Enum.Material.Neon)
	box(m, Vector3.new(1.6, 0.45, 0.06), cf * CFrame.new(0, 3.9, -1.93), red, Enum.Material.Neon)
	box(m, Vector3.new(4.3, 0.08, 0.05), cf * CFrame.new(0, 2.2, -1.92), Color3.fromRGB(170, 170, 175))
end

-- Warehouse -----------------------------------------------------------------------------

function Builders.Crates(parent, cf)
	local m = model(parent, "Crates")
	local wood = Color3.fromRGB(190, 145, 90)
	box(
		m,
		Vector3.new(3, 3, 3),
		cf * CFrame.new(-2, 1.5, -1.7) * CFrame.Angles(0, math.rad(math.random(-8, 8)), 0),
		wood,
		Enum.Material.WoodPlanks
	)
	box(
		m,
		Vector3.new(3, 3, 3),
		cf * CFrame.new(1.4, 1.5, -1.8) * CFrame.Angles(0, math.rad(math.random(-8, 8)), 0),
		wood,
		Enum.Material.WoodPlanks
	)
	box(
		m,
		Vector3.new(2.6, 2.6, 2.6),
		cf * CFrame.new(-1.8, 4.3, -1.7) * CFrame.Angles(0, math.rad(math.random(-15, 15)), 0),
		wood:Lerp(Color3.new(), 0.15),
		Enum.Material.WoodPlanks
	)
	box(
		m,
		Vector3.new(2, 1.4, 2),
		cf * CFrame.new(3.5, 0.7, -3.5),
		Color3.fromRGB(175, 140, 100),
		Enum.Material.Cardboard
	)
end

function Builders.Barrels(parent, cf)
	local m = model(parent, "Barrels")
	local colors = { Color3.fromRGB(190, 50, 40), Color3.fromRGB(50, 90, 170), Color3.fromRGB(220, 180, 40) }
	for i, x in { -2.6, 0, 2.6 } do
		local color = colors[i]
		cylinder(m, 3.4, 2.3, cf * CFrame.new(x, 1.7, -1.4), color, Enum.Material.Metal)
		cylinder(m, 0.2, 2.4, cf * CFrame.new(x, 2.6, -1.4), color:Lerp(Color3.new(), 0.3), Enum.Material.Metal)
		cylinder(m, 0.2, 2.4, cf * CFrame.new(x, 0.8, -1.4), color:Lerp(Color3.new(), 0.3), Enum.Material.Metal)
	end
end

function Builders.Rack(parent, cf)
	local m = model(parent, "Rack")
	local steel = Color3.fromRGB(60, 90, 150)
	for _, x in { -3.6, 3.6 } do
		for _, z in { -0.4, -2.6 } do
			box(m, Vector3.new(0.3, 8, 0.3), cf * CFrame.new(x, 4, z), steel, Enum.Material.Metal)
		end
	end
	for _, y in { 0.4, 3, 5.6 } do
		box(
			m,
			Vector3.new(7.5, 0.25, 2.5),
			cf * CFrame.new(0, y, -1.5),
			Color3.fromRGB(230, 150, 40),
			Enum.Material.Metal
		)
		local x = -3.2
		while x < 2.6 do
			local w = 1.2 + math.random() * 0.9
			if math.random() < 0.8 then
				local h = 1 + math.random() * 1.2
				box(
					m,
					Vector3.new(w, h, 1.8),
					cf * CFrame.new(x + w / 2, y + 0.125 + h / 2, -1.5),
					Color3.fromRGB(180, 140, 95),
					Enum.Material.Cardboard
				)
			end
			x += w + 0.15
		end
	end
end

-- Shared fixtures --------------------------------------------------------------------------

-- Wall light at about head height + 5. Deep lamps are tagged to flicker on clients.
function MazeProps.Lamp(parent: Instance, cf: CFrame, color: Color3, flicker: boolean)
	local m = model(parent, "Lamp")
	box(m, Vector3.new(1.8, 0.3, 0.8), cf * CFrame.new(0, 9.2, -0.4), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
	local bulb = box(m, Vector3.new(1.4, 0.6, 0.5), cf * CFrame.new(0, 9.65, -0.45), color, Enum.Material.Neon)
	bulb.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 22
	light.Brightness = 1.3
	light.Shadows = false
	light.Parent = bulb
	if flicker then
		CollectionService:AddTag(bulb, "FlickerLight")
	end
end

-- Green EXIT sign above a doorway, facing into the room it is mounted in.
function MazeProps.ExitSign(parent: Instance, cf: CFrame)
	local sign = box(parent, Vector3.new(4.5, 1.5, 0.3), cf, Color3.fromRGB(25, 170, 80), Enum.Material.Neon)
	sign.Name = "ExitSign"
	sign.CanCollide = false
	surfaceText(sign, "🏃 EXIT", Color3.fromRGB(255, 255, 255))
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Front
	light.Color = Color3.fromRGB(80, 255, 140)
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = sign
end

function MazeProps.Has(kind: string): boolean
	return Builders[kind] ~= nil
end

function MazeProps.Build(kind: string, parent: Instance, cf: CFrame)
	local builder = Builders[kind]
	if builder then
		builder(parent, cf)
	else
		warn(`[MazeProps] Unknown prop "{kind}"`)
	end
end

return MazeProps
