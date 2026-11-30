--!strict
-- Minimap on the right side of the screen. Press M (or click the header) to fold it.
--
-- Oriented like your view when you face the burning building: the fire core is at the
-- top, the street + fire station at the bottom, and world -X is on the right.
-- Static layer (walls, shelters, elevators) is rebuilt when the maze changes
-- (workspace attribute "MazeLayout"); the dynamic layer (you, other players, trapped
-- pets, fires, the wave) refreshes a few times per second.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Pets = require(ReplicatedStorage.Shared.Pets)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local WaveTypes = require(ReplicatedStorage.Shared.WaveTypes)
local UI = require(script.Parent.Parent.UI)

local player = Players.LocalPlayer

local W, D, CS = Config.Maze.Width, Config.Maze.Depth, Config.Maze.CellSize
local MAZE_HALF = W * CS / 2
local X_HALF = MAZE_HALF + Config.Base.SidePadding
local Z_MIN, Z_MAX = -Config.Base.Depth, D * CS
local MAP_W = 170
local MAP_H = math.floor(MAP_W * (Z_MAX - Z_MIN) / (2 * X_HALF))
local WALL = Color3.fromRGB(225, 225, 235)

local MinimapController = {}

local canvas: Frame
local staticLayer: Frame
local dynamicLayer: Frame
local waveBand: Frame
local arrow: TextLabel
local waveState: Types.WaveState = { phase = "Calm", waveNumber = 0 }

-- World position -> map scale position (0..1).
local function toMap(x: number, z: number): Vector2
	return Vector2.new((X_HALF - x) / (2 * X_HALF), 1 - (z - Z_MIN) / (Z_MAX - Z_MIN))
end

local function rect(
	parent: Instance,
	x1: number,
	z1: number,
	x2: number,
	z2: number,
	color: Color3,
	transparency: number?
): Frame
	local a, b = toMap(x1, z1), toMap(x2, z2)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.Position = UDim2.fromScale(math.min(a.X, b.X), math.min(a.Y, b.Y))
	f.Size = UDim2.fromScale(math.abs(a.X - b.X), math.abs(a.Y - b.Y))
	f.Parent = parent
	return f
end

-- A wall segment 2px thick (horizontal when z1 == z2, vertical when x1 == x2).
local function line(x1: number, z1: number, x2: number, z2: number)
	local a, b = toMap(x1, z1), toMap(x2, z2)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = WALL
	if z1 == z2 then
		f.AnchorPoint = Vector2.new(0, 0.5)
		f.Position = UDim2.fromScale(math.min(a.X, b.X), a.Y)
		f.Size = UDim2.new(math.abs(a.X - b.X), 2, 0, 2)
	else
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.fromScale(a.X, math.min(a.Y, b.Y))
		f.Size = UDim2.new(0, 2, math.abs(a.Y - b.Y), 2)
	end
	f.Parent = staticLayer
end

local function icon(parent: Instance, text: string, x: number, z: number, size: number)
	local p = toMap(x, z)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(p.X, p.Y)
	l.Size = UDim2.fromOffset(size, size)
	l.TextScaled = true
	l.Text = text
	l.ZIndex = 4
	l.Parent = parent
end

local function drawStatic()
	staticLayer:ClearAllChildren()
	-- Street + station
	rect(staticLayer, -X_HALF, Z_MIN, X_HALF, 0, Color3.fromRGB(70, 55, 55))
	rect(staticLayer, -X_HALF, -26, X_HALF, -4, Color3.fromRGB(45, 47, 52))
	local pad = toMap(0, -15)
	local padDot = Instance.new("Frame")
	padDot.AnchorPoint = Vector2.new(0.5, 0.5)
	padDot.Position = UDim2.fromScale(pad.X, pad.Y)
	padDot.Size = UDim2.fromOffset(12, 12)
	padDot.BackgroundColor3 = UI.Gold
	padDot.ZIndex = 3
	padDot.Parent = staticLayer
	UI.Round(padDot)
	UI.Stroke(padDot, UI.White, 1.5)
	icon(staticLayer, "🚒", 0, Z_MIN + 14, 16)
	-- Building floor, with a glow toward the fire
	local floor = rect(staticLayer, -MAZE_HALF, 0, MAZE_HALF, Z_MAX, UI.White)
	UI.Gradient(floor, Color3.fromRGB(150, 60, 30), Color3.fromRGB(45, 48, 62))
	icon(staticLayer, "🔥", 0, Z_MAX - 6, 14)

	local layout = workspace:GetAttribute("MazeLayout")
	if typeof(layout) ~= "string" or #layout < W * D * 2 then
		return
	end
	for y = 1, D do
		for x = 1, W do
			local i = (y - 1) * W + x
			local bits = tonumber(string.sub(layout, i * 2 - 1, i * 2 - 1), 16) or 0
			local kind = string.sub(layout, i * 2, i * 2)
			local x0, x1 = (x - 1) * CS - MAZE_HALF, x * CS - MAZE_HALF
			local z0, z1 = (y - 1) * CS, y * CS
			if kind == "s" then
				rect(staticLayer, x0 + 2, z0 + 2, x1 - 2, z1 - 2, Color3.fromRGB(60, 200, 100), 0.15)
			elseif kind == "e" then
				rect(staticLayer, x0 + 2, z0 + 2, x1 - 2, z1 - 2, Color3.fromRGB(150, 90, 220), 0.15)
			end
			if bit32.band(bits, 1) == 0 then
				line(x0, z1, x1, z1)
			end
			if bit32.band(bits, 4) == 0 then
				line(x1, z0, x1, z1)
			end
			if x == 1 and bit32.band(bits, 8) == 0 then
				line(x0, z0, x0, z1)
			end
			if y == 1 and bit32.band(bits, 2) == 0 then
				line(x0, z0, x1, z0)
			end
		end
	end
end

-- Pool of dots reused every refresh.
local dots: { Frame } = {}
local function dot(index: number, x: number, z: number, color: Color3, size: number, outline: boolean)
	local f = dots[index]
	if not f then
		local made = Instance.new("Frame")
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.BorderSizePixel = 0
		made.ZIndex = 5
		made.Parent = dynamicLayer
		UI.Round(made)
		local stroke = UI.Stroke(made, Color3.new(0, 0, 0), 1, 0.3)
		stroke.Name = "Outline"
		dots[index] = made
		f = made
	end
	local p = toMap(math.clamp(x, -X_HALF, X_HALF), math.clamp(z, Z_MIN, Z_MAX))
	f.Position = UDim2.fromScale(p.X, p.Y)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	local stroke = f:FindFirstChild("Outline") :: UIStroke
	stroke.Color = if outline then UI.White else Color3.new(0, 0, 0)
	f.Visible = true
end

local function refreshDynamic()
	local n = 0
	-- Trapped pets in their rarity colour
	local petsFolder = workspace:FindFirstChild("TrappedPets")
	if petsFolder then
		for _, pet in petsFolder:GetChildren() do
			if pet:IsA("Model") then
				local def = Pets.ById[(pet:GetAttribute("PetId") :: string?) or ""]
				local pos = pet:GetPivot().Position
				n += 1
				dot(n, pos.X, pos.Z, if def then Pets.RarityColors[def.rarity] else UI.White, 6, false)
			end
		end
	end
	-- Flare-ups
	local flares = workspace:FindFirstChild("Flares")
	if flares then
		for _, flare in flares:GetChildren() do
			if flare:IsA("BasePart") then
				n += 1
				local big = flare.Name == "BigFire"
				dot(
					n,
					flare.Position.X,
					flare.Position.Z,
					if big then Color3.fromRGB(255, 50, 20) else Color3.fromRGB(255, 160, 40),
					if big then 10 else 7,
					false
				)
			end
		end
	end
	-- Other players
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if other ~= player and character then
			local pos = character:GetPivot().Position
			n += 1
			dot(n, pos.X, pos.Z, Color3.fromRGB(90, 180, 255), 8, true)
		end
	end
	for i = n + 1, #dots do
		dots[i].Visible = false
	end

	-- You: an arrow pointing where your character faces
	local character = player.Character
	if character then
		local pivot = character:GetPivot()
		local p = toMap(math.clamp(pivot.X, -X_HALF, X_HALF), math.clamp(pivot.Z, Z_MIN, Z_MAX))
		local look = pivot.LookVector
		arrow.Position = UDim2.fromScale(p.X, p.Y)
		arrow.Rotation = math.deg(math.atan2(-look.X, look.Z))
		arrow.Visible = true
	else
		arrow.Visible = false
	end

	-- The wave sweeping toward the street
	local s = waveState
	if s.phase == "Wave" and s.startTime and s.startZ and s.speed and s.thickness and s.waveId then
		local front = s.startZ - s.speed * (workspace:GetServerTimeNow() - s.startTime)
		local zLow, zHigh = math.max(front, 0), math.min(front + s.thickness, Z_MAX)
		if zHigh > zLow then
			local a, b = toMap(MAZE_HALF, zHigh), toMap(-MAZE_HALF, zLow)
			waveBand.Position = UDim2.fromScale(a.X, a.Y)
			waveBand.Size = UDim2.fromScale(b.X - a.X, b.Y - a.Y)
			local wave = WaveTypes[s.waveId]
			local smoke = wave ~= nil and wave.element == "Smoke"
			waveBand.BackgroundColor3 = if smoke then Color3.fromRGB(140, 140, 150) else Color3.fromRGB(255, 80, 30)
			waveBand.Visible = true
			return
		end
	end
	waveBand.Visible = false
end

function MinimapController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Minimap"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = UI.Panel(gui, "MapPanel")
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -12, 0.5, 0)
	local fullSize = UDim2.fromOffset(MAP_W + 16, MAP_H + 64)
	local foldedSize = UDim2.fromOffset(MAP_W + 16, 34)
	panel.Size = fullSize
	panel.ClipsDescendants = true

	local header = Instance.new("TextButton")
	header.BackgroundTransparency = 1
	header.Position = UDim2.fromOffset(8, 4)
	header.Size = UDim2.new(1, -16, 0, 26)
	header.Font = UI.Font
	header.TextScaled = true
	header.TextColor3 = UI.White
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Text = "🗺️ MAP  (M)"
	header.Parent = panel

	canvas = Instance.new("Frame")
	canvas.Position = UDim2.fromOffset(8, 34)
	canvas.Size = UDim2.fromOffset(MAP_W, MAP_H)
	canvas.BackgroundColor3 = UI.Darker
	canvas.ClipsDescendants = true
	canvas.Parent = panel
	UI.Corner(canvas, 8)

	staticLayer = Instance.new("Frame")
	staticLayer.BackgroundTransparency = 1
	staticLayer.Size = UDim2.fromScale(1, 1)
	staticLayer.Parent = canvas
	dynamicLayer = Instance.new("Frame")
	dynamicLayer.BackgroundTransparency = 1
	dynamicLayer.Size = UDim2.fromScale(1, 1)
	dynamicLayer.ZIndex = 2
	dynamicLayer.Parent = canvas

	waveBand = Instance.new("Frame")
	waveBand.BorderSizePixel = 0
	waveBand.BackgroundTransparency = 0.35
	waveBand.Visible = false
	waveBand.ZIndex = 3
	waveBand.Parent = dynamicLayer

	arrow = Instance.new("TextLabel")
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(18, 18)
	arrow.BackgroundTransparency = 1
	arrow.Font = UI.Font
	arrow.TextScaled = true
	arrow.TextColor3 = UI.Gold
	arrow.TextStrokeTransparency = 0
	arrow.Text = "▲"
	arrow.ZIndex = 8
	arrow.Parent = dynamicLayer

	local legend = UI.Label(panel, "🟩 Shelter  🟪 Elevator  ● Pets", UDim2.new(1, -16, 0, 18), UI.Muted, 14)
	legend.Position = UDim2.new(0, 8, 1, -24)

	local folded = false
	local function setFolded(value: boolean)
		folded = value
		canvas.Visible = not value
		legend.Visible = not value
		UI.Tween(panel, 0.2, { Size = if value then foldedSize else fullSize })
		header.Text = if value then "🗺️ MAP  (M) ▼" else "🗺️ MAP  (M)"
	end
	header.Activated:Connect(function()
		setFolded(not folded)
	end)
	ContextActionService:BindAction("ToggleMap", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			setFolded(not folded)
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.M)
	-- Small screens (phones) start with the map folded.
	local camera = workspace.CurrentCamera
	if camera and camera.ViewportSize.Y < 600 then
		setFolded(true)
	end

	Remotes.WaveState.OnClientEvent:Connect(function(state: Types.WaveState)
		waveState = state
	end)
	workspace:GetAttributeChangedSignal("MazeLayout"):Connect(drawStatic)
	drawStatic()

	while true do
		if not folded then
			refreshDynamic()
		end
		task.wait(0.15)
	end
end

return MinimapController
