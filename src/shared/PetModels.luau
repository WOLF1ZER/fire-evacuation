--!strict
-- 3D pet models built from parts (no uploaded meshes needed). Used by the server for the
-- trapped pets, and by clients for pets following their carrier and the Pet Index.
--
-- Build(id, scale) returns a Model named "Rig" whose PrimaryPart is "Body". The pet faces
-- -Z (its LookVector), the body centre is at the pivot, and the feet touch y = -1.3 * scale.
-- All parts are anchored and non-colliding; move the whole thing with Rig:PivotTo().

local PetModels = {}

type Add = (shape: Enum.PartType, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?) -> Part

local BLACK = Color3.fromRGB(25, 22, 22)
local WHITE = Color3.fromRGB(250, 250, 250)
local PINK = Color3.fromRGB(255, 160, 175)

local BALL = Enum.PartType.Ball
local BLOCK = Enum.PartType.Block
local CYL = Enum.PartType.Cylinder

-- Shared face: eyes with highlights, nose, blush.
local function face(add: Add, noseColor: Color3, eyeY: number?)
	local y = eyeY or 0.25
	for _, side in { -1, 1 } do
		add(BALL, Vector3.one * 0.5, CFrame.new(side * 0.45, y, -1.08), BLACK)
		add(BALL, Vector3.one * 0.17, CFrame.new(side * 0.4, y + 0.1, -1.3), WHITE)
		add(BALL, Vector3.one * 0.32, CFrame.new(side * 0.78, y - 0.35, -0.95), PINK).Transparency = 0.35
	end
	add(BALL, Vector3.one * 0.26, CFrame.new(0, y - 0.25, -1.27), noseColor)
end

local function feet(add: Add, color: Color3)
	for _, x in { -0.6, 0.6 } do
		for _, z in { -0.5, 0.5 } do
			add(BALL, Vector3.one * 0.65, CFrame.new(x, -1.05, z), color)
		end
	end
end

-- A pointy ear: a square tipped 45 degrees, half sunk into the head = a triangle.
local function pointyEar(add: Add, side: number, color: Color3, inner: Color3?)
	local base = CFrame.new(side * 0.62, 1.05, 0.05) * CFrame.Angles(0, 0, math.rad(45 + side * 10))
	add(BLOCK, Vector3.new(0.85, 0.85, 0.3), base, color)
	if inner then
		add(BLOCK, Vector3.new(0.5, 0.5, 0.05), base * CFrame.new(0, 0, -0.17), inner)
	end
end

local Builders: { [string]: (add: Add) -> () } = {}

function Builders.Kitten(add)
	local fur = Color3.fromRGB(255, 165, 85)
	add(BALL, Vector3.one * 2.6, CFrame.new(), fur)
	for _, side in { -1, 1 } do
		pointyEar(add, side, fur, PINK)
		-- stripes
		add(BLOCK, Vector3.new(0.15, 0.6, 0.9), CFrame.new(side * 1.22, 0.4, 0.2), Color3.fromRGB(220, 120, 50))
	end
	add(BLOCK, Vector3.new(0.9, 0.15, 0.6), CFrame.new(0, 1.28, 0.1), Color3.fromRGB(220, 120, 50))
	face(add, PINK)
	feet(add, Color3.fromRGB(255, 220, 190))
	add(CYL, Vector3.new(1.6, 0.35, 0.35), CFrame.new(0, 0.2, 1.45) * CFrame.Angles(0, math.rad(90), math.rad(55)), fur)
end

function Builders.Puppy(add)
	local fur = Color3.fromRGB(215, 165, 110)
	local ear = Color3.fromRGB(140, 90, 55)
	add(BALL, Vector3.one * 2.6, CFrame.new(), fur)
	for _, side in { -1, 1 } do
		add(
			BLOCK,
			Vector3.new(0.4, 1.2, 0.7),
			CFrame.new(side * 1.25, 0.35, 0) * CFrame.Angles(0, 0, math.rad(side * -15)),
			ear
		)
	end
	add(BALL, Vector3.one * 1, CFrame.new(0.45, 0.55, -0.85), WHITE) -- eye patch
	face(add, BLACK)
	add(BLOCK, Vector3.new(0.3, 0.1, 0.35), CFrame.new(0, -0.35, -1.25), Color3.fromRGB(255, 110, 130))
	feet(add, ear)
	add(CYL, Vector3.new(0.9, 0.35, 0.35), CFrame.new(0, 0.4, 1.35) * CFrame.Angles(0, math.rad(90), math.rad(40)), fur)
end

function Builders.Bunny(add)
	local fur = Color3.fromRGB(245, 245, 245)
	add(BALL, Vector3.one * 2.5, CFrame.new(), fur)
	for _, side in { -1, 1 } do
		local ear = CFrame.new(side * 0.42, 1.85, 0.1) * CFrame.Angles(0, 0, math.rad(side * -10))
		add(BLOCK, Vector3.new(0.5, 1.7, 0.28), ear, fur)
		add(BLOCK, Vector3.new(0.28, 1.3, 0.05), ear * CFrame.new(0, 0, -0.15), PINK)
	end
	face(add, PINK)
	add(BLOCK, Vector3.new(0.3, 0.25, 0.1), CFrame.new(0, -0.38, -1.2), WHITE)
	feet(add, fur)
	add(BALL, Vector3.one * 0.8, CFrame.new(0, -0.3, 1.25), fur)
end

function Builders.Hamster(add)
	local fur = Color3.fromRGB(235, 180, 105)
	add(BALL, Vector3.one * 2.5, CFrame.new(), fur)
	add(BALL, Vector3.one * 1.8, CFrame.new(0, -0.3, -0.5), Color3.fromRGB(255, 240, 220)) -- belly
	for _, side in { -1, 1 } do
		add(BALL, Vector3.one * 0.6, CFrame.new(side * 0.75, 1.05, 0.1), fur)
		add(BALL, Vector3.one * 0.35, CFrame.new(side * 0.75, 1.05, -0.12), PINK)
		add(BALL, Vector3.one * 0.95, CFrame.new(side * 0.85, -0.2, -0.6), Color3.fromRGB(255, 225, 200)) -- chubby cheeks
	end
	face(add, PINK, 0.35)
	feet(add, PINK)
end

function Builders.Parrot(add)
	local green = Color3.fromRGB(60, 185, 80)
	add(BALL, Vector3.one * 2.4, CFrame.new(), green)
	add(BALL, Vector3.one * 1.4, CFrame.new(0, 0.75, -0.2), Color3.fromRGB(235, 60, 50)) -- red head
	for _, side in { -1, 1 } do
		add(
			BLOCK,
			Vector3.new(0.3, 1.4, 1.6),
			CFrame.new(side * 1.15, -0.1, 0.2) * CFrame.Angles(math.rad(15), 0, math.rad(side * 10)),
			Color3.fromRGB(50, 120, 220)
		)
		add(BALL, Vector3.one * 0.42, CFrame.new(side * 0.42, 0.7, -0.75), BLACK)
		add(BALL, Vector3.one * 0.15, CFrame.new(side * 0.38, 0.78, -0.95), WHITE)
	end
	add(BALL, Vector3.one * 0.6, CFrame.new(0, 0.35, -1.1), Color3.fromRGB(255, 190, 40)) -- beak
	add(BLOCK, Vector3.new(0.15, 0.6, 0.5), CFrame.new(0, 1.55, 0), Color3.fromRGB(255, 200, 50)) -- crest
	for i, color in { Color3.fromRGB(235, 60, 50), Color3.fromRGB(50, 120, 220), Color3.fromRGB(255, 200, 50) } do
		add(
			BLOCK,
			Vector3.new(0.35, 0.15, 1.8),
			CFrame.new((i - 2) * 0.35, -0.4, 1.6) * CFrame.Angles(math.rad(25), 0, 0),
			color
		)
	end
	for _, x in { -0.4, 0.4 } do
		add(BLOCK, Vector3.new(0.2, 0.5, 0.2), CFrame.new(x, -1.1, 0), Color3.fromRGB(120, 110, 100))
	end
end

function Builders.Fox(add)
	local fur = Color3.fromRGB(240, 120, 40)
	add(BALL, Vector3.one * 2.6, CFrame.new(), fur)
	add(BALL, Vector3.one * 1.5, CFrame.new(0, -0.45, -0.7), WHITE) -- muzzle + chest
	for _, side in { -1, 1 } do
		pointyEar(add, side, fur, BLACK)
	end
	face(add, BLACK)
	feet(add, BLACK)
	add(BALL, Vector3.one * 1.3, CFrame.new(0.3, 0.1, 1.5), fur) -- bushy tail
	add(BALL, Vector3.one * 1.1, CFrame.new(0.6, 0.6, 2.3), fur)
	add(BALL, Vector3.one * 0.8, CFrame.new(0.75, 1, 2.9), WHITE)
end

function Builders.Panda(add)
	add(BALL, Vector3.one * 2.8, CFrame.new(), WHITE)
	for _, side in { -1, 1 } do
		add(BALL, Vector3.one * 0.8, CFrame.new(side * 0.85, 1.1, 0.1), BLACK) -- ears
		add(BALL, Vector3.one * 0.75, CFrame.new(side * 0.47, 0.25, -0.95), BLACK) -- eye patches
		add(BALL, Vector3.one * 0.9, CFrame.new(side * 1.2, -0.4, -0.2), BLACK) -- arms
	end
	face(add, BLACK)
	feet(add, BLACK)
	add(
		BLOCK,
		Vector3.new(0.3, 1.8, 0.3),
		CFrame.new(1.35, 0, -0.5) * CFrame.Angles(math.rad(20), 0, math.rad(-10)),
		Color3.fromRGB(120, 200, 90)
	) -- bamboo
end

function Builders.Dalmatian(add)
	local fur = Color3.fromRGB(255, 240, 190)
	add(BALL, Vector3.one * 2.7, CFrame.new(), fur, Enum.Material.SmoothPlastic)
	for _, spot in
		{
			Vector3.new(0.9, 0.8, 0.4),
			Vector3.new(-1, 0.2, 0.6),
			Vector3.new(0.3, 1.1, 0.7),
			Vector3.new(-0.5, -0.5, 1),
			Vector3.new(1.1, -0.3, 0.6),
		}
	do
		add(BALL, Vector3.one * 0.55, CFrame.new(spot.Unit * 1.22), BLACK)
	end
	for _, side in { -1, 1 } do
		add(
			BLOCK,
			Vector3.new(0.4, 1.2, 0.7),
			CFrame.new(side * 1.28, 0.35, 0) * CFrame.Angles(0, 0, math.rad(side * -15)),
			BLACK
		)
	end
	face(add, BLACK)
	-- Golden collar with a tag
	add(
		CYL,
		Vector3.new(0.35, 2.75, 2.75),
		CFrame.new(0, -0.65, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(255, 200, 40),
		Enum.Material.Neon
	)
	add(BALL, Vector3.one * 0.45, CFrame.new(0, -0.95, -1.25), Color3.fromRGB(255, 220, 80), Enum.Material.Neon)
	feet(add, fur)
end

function Builders.Phoenix(add)
	local body = Color3.fromRGB(255, 90, 40)
	local flame = Color3.fromRGB(255, 190, 50)
	local core = add(BALL, Vector3.one * 2.4, CFrame.new(), body)
	for _, side in { -1, 1 } do
		add(
			BLOCK,
			Vector3.new(0.2, 1.2, 1.8),
			CFrame.new(side * 1.25, 0.3, 0.3) * CFrame.Angles(math.rad(20), 0, math.rad(side * 35)),
			flame,
			Enum.Material.Neon
		)
		add(
			BLOCK,
			Vector3.new(0.15, 0.8, 1.2),
			CFrame.new(side * 1.7, 0.9, 0.5) * CFrame.Angles(math.rad(20), 0, math.rad(side * 55)),
			Color3.fromRGB(255, 120, 40),
			Enum.Material.Neon
		)
		add(BALL, Vector3.one * 0.42, CFrame.new(side * 0.42, 0.35, -1.0), BLACK)
		add(BALL, Vector3.one * 0.15, CFrame.new(side * 0.38, 0.45, -1.2), WHITE)
	end
	add(BALL, Vector3.one * 0.5, CFrame.new(0, 0.05, -1.15), Color3.fromRGB(255, 220, 90)) -- beak
	for i = -1, 1 do
		add(
			BLOCK,
			Vector3.new(0.18, 0.9, 0.35),
			CFrame.new(i * 0.3, 1.45, 0) * CFrame.Angles(0, 0, math.rad(i * -20)),
			flame,
			Enum.Material.Neon
		)
		add(
			BLOCK,
			Vector3.new(0.3, 0.15, 1.6),
			CFrame.new(i * 0.3, -0.3, 1.5) * CFrame.Angles(math.rad(30), 0, 0),
			flame,
			Enum.Material.Neon
		)
	end
	for _, x in { -0.4, 0.4 } do
		add(BLOCK, Vector3.new(0.2, 0.5, 0.2), CFrame.new(x, -1.1, 0), Color3.fromRGB(255, 200, 80))
	end
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 4
	fire.Color = Color3.fromRGB(255, 150, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 230, 120)
	fire.Parent = core
end

local function generic(add: Add)
	add(BALL, Vector3.one * 2.6, CFrame.new(), Color3.fromRGB(200, 200, 200))
	face(add, PINK)
	feet(add, Color3.fromRGB(170, 170, 170))
end

function PetModels.Build(id: string, scale: number?): Model
	local s = scale or 1
	local rig = Instance.new("Model")
	rig.Name = "Rig"
	local first: Part? = nil
	local add: Add = function(shape, size, offset, color, material)
		local p = Instance.new("Part")
		p.Shape = shape
		p.Size = size * s
		p.CFrame = CFrame.new(offset.Position * s) * offset.Rotation
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = rig
		if not first then
			first = p
		end
		return p
	end
	local builder = Builders[id] or generic
	builder(add)
	local body = first :: Part
	body.Name = "Body"
	body.CanQuery = true
	rig.PrimaryPart = body
	return rig
end

-- Turns a model into a dark silhouette (for pets you haven't discovered yet).
function PetModels.Silhouette(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = Color3.fromRGB(20, 22, 32)
			d.Material = Enum.Material.SmoothPlastic
			d.Transparency = 0
		elseif d:IsA("Fire") or d:IsA("ParticleEmitter") or d:IsA("Light") then
			d:Destroy()
		end
	end
end

return PetModels
