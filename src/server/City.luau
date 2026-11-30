--!strict
-- The outside of the burning building + the city around it:
--   * a tall facade above the maze walls (front and sides) in the theme's materials,
--     with glowing windows (orange = fire inside), smoke pouring out of some of them,
--     and a big sign above the entrance with the building's name
--   * smoke columns rising from the roof (more toward the fire core)
--   * a skyline of city blocks around everything, outside the play area

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Themes = require(game:GetService("ReplicatedStorage").Shared.Themes)

local City = {}

export type Options = {
	mazeHalf: number,
	zMax: number,
	wallHeight: number,
	wallThickness: number,
	streetHalf: number, -- half width of the street area (skyline starts beyond it)
}

local FACADE_TOP = 46
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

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

local function smokeEmitter(parent: Instance, direction: Enum.NormalId, size: number, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SMOKE
	e.Color = ColorSequence.new(Color3.fromRGB(70, 65, 65), Color3.fromRGB(35, 32, 32))
	e.Size = NumberSequence.new(size * 0.4, size)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.3, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(5, 9)
	e.Speed = NumberRange.new(3, 6)
	e.SpreadAngle = Vector2.new(15, 15)
	e.Acceleration = Vector3.new(0, 3, 0)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Rotation = NumberRange.new(0, 360)
	e.EmissionDirection = direction
	e.Rate = rate
	e.Parent = parent
end

-- A window on a wall. `fire` (0..1) decides how likely it glows orange.
local function window(parent: Instance, cf: CFrame, fire: number, smokeBudget: { n: number })
	local burning = math.random() < fire
	local lit = burning or math.random() < 0.35
	local color = if burning
		then Color3.fromRGB(255, 120, 40)
		elseif lit then Color3.fromRGB(255, 220, 150)
		else Color3.fromRGB(45, 55, 75)
	local w = part(parent, Vector3.new(6, 5, 0.3), cf, color, if lit then Enum.Material.Neon else Enum.Material.Glass)
	w.CanCollide = false
	-- Frame and sill
	part(
		parent,
		Vector3.new(6.8, 0.5, 0.6),
		cf * CFrame.new(0, -2.75, -0.2),
		Color3.fromRGB(220, 215, 205),
		Enum.Material.Concrete
	).CanCollide =
		false
	if burning and smokeBudget.n > 0 then
		smokeBudget.n -= 1
		smokeEmitter(w, Enum.NormalId.Front, 8, 3)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 120, 40)
		light.Range = 14
		light.Brightness = 2
		light.Parent = w
	end
end

local function facade(parent: Instance, theme: Themes.Theme, o: Options)
	local h = FACADE_TOP - o.wallHeight
	local y = o.wallHeight + h / 2
	local color = theme.wallColor:Lerp(Color3.fromRGB(80, 75, 70), 0.25)
	local width = o.mazeHalf * 2 + o.wallThickness
	local smokeBudget = { n = 8 }

	-- Front (faces the street, -Z)
	part(parent, Vector3.new(width, h, o.wallThickness), CFrame.new(0, y, 0), color, theme.wallMaterial)
	part(
		parent,
		Vector3.new(width + 2, 1.5, o.wallThickness + 1.5),
		CFrame.new(0, FACADE_TOP + 0.75, 0),
		theme.trimColor,
		Enum.Material.Concrete
	)
	part(
		parent,
		Vector3.new(width + 1, 1, o.wallThickness + 1),
		CFrame.new(0, o.wallHeight + 0.5, 0),
		theme.trimColor,
		Enum.Material.Concrete
	)
	local faceZ = -o.wallThickness / 2 - 0.15
	for row, wy in { 24, 32, 40 } do
		for x = -o.mazeHalf + 10, o.mazeHalf - 10, 14 do
			if not (row == 1 and math.abs(x) < 24) then -- leave room for the big sign
				-- Windows put their sill and smoke on local -Z, which already faces the street here.
				window(parent, CFrame.new(x, wy, faceZ), 0.12 + row * 0.05, smokeBudget)
			end
		end
	end

	-- Big building sign above the entrance
	local board = part(
		parent,
		Vector3.new(40, 7, 0.6),
		CFrame.new(0, 23.5, faceZ - 0.3),
		Color3.fromRGB(30, 32, 45),
		Enum.Material.Metal
	)
	board.CanCollide = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.PixelsPerStud = 20
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 240, 200)
	label.TextStrokeColor3 = Color3.fromRGB(200, 60, 20)
	label.TextStrokeTransparency = 0
	label.Text = `{theme.icon} {string.upper(theme.name)}`
	label.Parent = gui
	gui.Parent = board
	-- Awning over the entrance
	part(
		parent,
		Vector3.new(16, 0.6, 5),
		CFrame.new(0, Config.Maze.DoorHeight + 2.5, -2.6),
		theme.trimColor,
		Enum.Material.Fabric
	).CanCollide =
		false

	-- Sides (only the upper part: the maze's own outer walls are below)
	for _, side in { -1, 1 } do
		local x = side * o.mazeHalf
		part(parent, Vector3.new(o.wallThickness, h, o.zMax), CFrame.new(x, y, o.zMax / 2), color, theme.wallMaterial)
		part(
			parent,
			Vector3.new(o.wallThickness + 1.5, 1.5, o.zMax + 2),
			CFrame.new(x, FACADE_TOP + 0.75, o.zMax / 2),
			theme.trimColor,
			Enum.Material.Concrete
		)
		local faceX = x + side * (o.wallThickness / 2 + 0.15)
		for _, wy in { 27, 39 } do
			for z = 14, o.zMax - 10, 18 do
				local fire = 0.1 + 0.7 * (z / o.zMax) ^ 2 -- burning windows near the fire core
				window(parent, CFrame.new(faceX, wy, z) * CFrame.Angles(0, math.rad(side * -90), 0), fire, smokeBudget)
			end
		end
	end

	-- Smoke columns above the roof, thicker toward the fire core
	for i = 1, 5 do
		local depth = 0.35 + i * 0.13
		local anchor = part(
			parent,
			Vector3.one,
			CFrame.new((math.random() - 0.5) * o.mazeHalf * 1.4, FACADE_TOP + 4, o.zMax * depth),
			Color3.new()
		)
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanQuery = false
		smokeEmitter(anchor, Enum.NormalId.Top, 24 + i * 4, 2 + i * 0.5)
	end
end

local SKY_COLORS = {
	Color3.fromRGB(120, 125, 135),
	Color3.fromRGB(150, 140, 125),
	Color3.fromRGB(95, 100, 115),
	Color3.fromRGB(170, 160, 150),
	Color3.fromRGB(110, 90, 85),
}

local function cityBlock(parent: Instance, center: Vector3, size: Vector3)
	local color = SKY_COLORS[math.random(1, #SKY_COLORS)]
	part(
		parent,
		size,
		CFrame.new(center + Vector3.new(0, size.Y / 2, 0)),
		color,
		if math.random() < 0.5 then Enum.Material.Concrete else Enum.Material.Brick
	)
	-- Window bands on every side (cheap: one glowing strip per floor band)
	for y = 10, size.Y - 6, 12 do
		local lit = math.random() < 0.55
		local stripColor = if lit then Color3.fromRGB(255, 225, 160) else Color3.fromRGB(50, 60, 80)
		local material = if lit then Enum.Material.Neon else Enum.Material.Glass
		local base = center + Vector3.new(0, y, 0)
		part(parent, Vector3.new(size.X * 0.85, 3, size.Z + 0.2), CFrame.new(base), stripColor, material).CanCollide =
			false
		part(parent, Vector3.new(size.X + 0.2, 3, size.Z * 0.85), CFrame.new(base), stripColor, material).CanCollide =
			false
	end
	-- Roof details
	if math.random() < 0.5 then
		part(
			parent,
			Vector3.new(size.X * 0.3, 4, size.Z * 0.3),
			CFrame.new(center + Vector3.new(0, size.Y + 2, 0)),
			color:Lerp(Color3.new(), 0.2),
			Enum.Material.Metal
		)
	end
end

local function skyline(parent: Instance, o: Options)
	local inner = math.max(o.streetHalf, o.mazeHalf) + 20
	-- Left and right of the whole play area
	for _, side in { -1, 1 } do
		local z = -80
		while z < o.zMax + 80 do
			local depth = 26 + math.random() * 18
			local width = 24 + math.random() * 20
			local height = 50 + math.random() * 90
			cityBlock(
				parent,
				Vector3.new(side * (inner + width / 2 + math.random() * 8), 0, z + depth / 2),
				Vector3.new(width, height, depth)
			)
			if math.random() < 0.6 then
				local w2 = 20 + math.random() * 16
				cityBlock(
					parent,
					Vector3.new(side * (inner + width + 14 + w2 / 2), 0, z + depth / 2),
					Vector3.new(w2, height + 30 + math.random() * 60, depth)
				)
			end
			z += depth + 6 + math.random() * 6
		end
	end
	-- Behind the fire core
	local x = -inner - 40
	while x < inner + 40 do
		local width = 28 + math.random() * 24
		cityBlock(
			parent,
			Vector3.new(x + width / 2, 0, o.zMax + 70 + math.random() * 20),
			Vector3.new(width, 60 + math.random() * 100, 30)
		)
		x += width + 8
	end
	-- Behind the fire station
	x = -inner
	while x < inner do
		local width = 26 + math.random() * 20
		cityBlock(
			parent,
			Vector3.new(x + width / 2, 0, -110 - math.random() * 20),
			Vector3.new(width, 50 + math.random() * 70, 28)
		)
		x += width + 8
	end
	-- Ground for the city
	part(
		parent,
		Vector3.new(inner * 2 + 400, 1, o.zMax + 400),
		CFrame.new(0, -0.6, o.zMax / 2),
		Color3.fromRGB(90, 92, 96),
		Enum.Material.Asphalt
	)
end

function City.Build(parent: Instance, theme: Themes.Theme, o: Options)
	local folder = Instance.new("Folder")
	folder.Name = "City"
	folder.Parent = parent
	facade(folder, theme, o)
	skyline(folder, o)
end

return City
