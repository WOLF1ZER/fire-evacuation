--!strict
-- Minimap (rounded square) in the top-left corner (Roblox chat is moved to the bottom-right for it).
--
--   * Centred on you and follows you; the fire core is always "up", the street "down"
--     (like your view when you face the burning building).
--   * M or a click switches between a close-up and the whole building.
--   * Shows walls, 🛡️ shelters (they pulse during fire waves), 🛗 elevator traps, the
--     triage pad, pets in their rarity colour, fires, other players, and you (arrow).
--   * Waves: a glowing band with a bright front edge and moving ▼ chevrons. When the
--     wave is outside the circle, an arrow on the ring points at it with the distance.
--   * A status pill under the map: calm / "FIRE in 4s" / "🔥 82 studs away".

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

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
local WORLD_W, WORLD_H = 2 * X_HALF, Z_MAX - Z_MIN

local SIZE = 200 -- circle diameter in pixels (before screen scaling)
local R = SIZE / 2
local ZOOM_NEAR = SIZE / 200 -- pixels per stud: ~200 studs across
local ZOOM_FAR = SIZE / WORLD_H -- the whole map fits

local WALL = Color3.fromRGB(235, 235, 245)
local FIRE_COLOR = Color3.fromRGB(255, 90, 30)
local SMOKE_COLOR = Color3.fromRGB(150, 150, 165)

local MinimapController = {}

local world: Frame -- the whole map; moved so you stay in the middle
local staticLayer: Frame
local dynamicLayer: Frame
local band: Frame
local bandGradient: UIGradient
local frontLine: Frame
local chevrons: { TextLabel } = {}
local edgeArrow: TextLabel
local statusPill: TextLabel
local shelters: { Frame } = {}
local zoom = ZOOM_NEAR
local waveState: Types.WaveState = { phase = "Calm", waveNumber = 0 }

-- World position -> map scale position (0..1). World -X is on the right (view from the street).
local function toMap(x: number, z: number): Vector2
	return Vector2.new((X_HALF - x) / WORLD_W, 1 - (z - Z_MIN) / WORLD_H)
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

-- Wall segment, 2px thick (horizontal when z1 == z2, vertical when x1 == x2).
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
	f.ZIndex = 2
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
	table.clear(shelters)
	-- Street, station and the building floor (glowing toward the fire)
	local street = rect(staticLayer, -X_HALF, Z_MIN, X_HALF, 0, UI.White)
	UI.Gradient(street, Color3.fromRGB(60, 62, 72), Color3.fromRGB(95, 45, 45))
	rect(staticLayer, -X_HALF, -26, X_HALF, -4, Color3.fromRGB(38, 40, 46))
	local pad = toMap(0, -15)
	local padDot = Instance.new("Frame")
	padDot.AnchorPoint = Vector2.new(0.5, 0.5)
	padDot.Position = UDim2.fromScale(pad.X, pad.Y)
	padDot.Size = UDim2.fromOffset(14, 14)
	padDot.BackgroundColor3 = UI.Gold
	padDot.ZIndex = 3
	padDot.Parent = staticLayer
	UI.Round(padDot)
	UI.Stroke(padDot, UI.White, 2)
	icon(staticLayer, "🐾", 0, -15, 10)
	icon(staticLayer, "🚒", 0, Z_MIN + 12, 16)
	local floor = rect(staticLayer, -MAZE_HALF, 0, MAZE_HALF, Z_MAX, UI.White)
	UI.Gradient(floor, Color3.fromRGB(120, 50, 30), Color3.fromRGB(40, 44, 60))
	icon(staticLayer, "🔥", MAZE_HALF * 0.6, Z_MAX - 8, 14)
	icon(staticLayer, "🔥", -MAZE_HALF * 0.6, Z_MAX - 8, 14)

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
				local room = rect(staticLayer, x0 + 2, z0 + 2, x1 - 2, z1 - 2, Color3.fromRGB(60, 210, 110), 0.25)
				UI.Corner(room, 4)
				table.insert(shelters, room)
				icon(staticLayer, "🛡️", (x0 + x1) / 2, (z0 + z1) / 2, 12)
			elseif kind == "e" then
				local room = rect(staticLayer, x0 + 2, z0 + 2, x1 - 2, z1 - 2, Color3.fromRGB(160, 90, 230), 0.3)
				UI.Corner(room, 4)
				icon(staticLayer, "🛗", (x0 + x1) / 2, (z0 + z1) / 2, 12)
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
local function dot(index: number, x: number, z: number, color: Color3, size: number, outline: Color3)
	local f = dots[index]
	if not f then
		local made = Instance.new("Frame")
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.BorderSizePixel = 0
		made.ZIndex = 6
		made.Parent = dynamicLayer
		UI.Round(made)
		UI.Stroke(made, Color3.new(0, 0, 0), 1.5, 0.2).Name = "Outline"
		dots[index] = made
		f = made
	end
	local p = toMap(x, z)
	f.Position = UDim2.fromScale(p.X, p.Y)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	local stroke = f:FindFirstChild("Outline") :: UIStroke
	stroke.Color = outline
	f.Visible = true
end

local function refreshDots()
	local n = 0
	local petsFolder = workspace:FindFirstChild("TrappedPets")
	if petsFolder then
		for _, pet in petsFolder:GetChildren() do
			if pet:IsA("Model") then
				local def = Pets.ById[(pet:GetAttribute("PetId") :: string?) or ""]
				local pos = pet:GetPivot().Position
				n += 1
				dot(n, pos.X, pos.Z, if def then Pets.RarityColors[def.rarity] else UI.White, 7, Color3.new(0, 0, 0))
			end
		end
	end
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
					if big then Color3.fromRGB(255, 50, 20) else Color3.fromRGB(255, 170, 40),
					if big then 11 else 8,
					Color3.fromRGB(255, 230, 150)
				)
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if other ~= player and character then
			local pos = character:GetPivot().Position
			n += 1
			dot(n, pos.X, pos.Z, Color3.fromRGB(90, 180, 255), 9, UI.White)
		end
	end
	for i = n + 1, #dots do
		dots[i].Visible = false
	end
end

-- Wave position right now (nil when no wave is passing).
local function waveFront(): (number?, number?, Types.Element?)
	local s = waveState
	if s.phase ~= "Wave" or not (s.startTime and s.startZ and s.speed and s.thickness and s.waveId) then
		return nil, nil, nil
	end
	local wave = WaveTypes[s.waveId]
	local front = s.startZ - s.speed * (workspace:GetServerTimeNow() - s.startTime)
	return front, s.thickness, if wave then wave.element else "Fire"
end

-- Every frame: keep you centred, draw the wave, point at it when it is off the map.
local function render(myX: number, myZ: number)
	local wPx, hPx = WORLD_W * zoom, WORLD_H * zoom
	world.Size = UDim2.fromOffset(wPx, hPx)
	local me = toMap(myX, myZ)
	world.Position = UDim2.fromOffset(R - me.X * wPx, R - me.Y * hPx)

	local front, thickness, element = waveFront()
	if not (front and thickness and element) then
		band.Visible = false
		frontLine.Visible = false
		edgeArrow.Visible = false
		for _, c in chevrons do
			c.Visible = false
		end
		return
	end
	local isFire = element == "Fire"
	local color = if isFire then FIRE_COLOR else SMOKE_COLOR
	local zLow, zHigh = math.max(front, Z_MIN), math.min(front + thickness, Z_MAX)
	if zHigh > zLow then
		local top, bottom = toMap(0, zHigh), toMap(0, zLow)
		band.Position = UDim2.fromScale(0, top.Y)
		band.Size = UDim2.fromScale(1, bottom.Y - top.Y)
		band.BackgroundColor3 = color
		-- Bright at the front (bottom edge, moving toward the street), fading behind it.
		bandGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.75, 0.45),
			NumberSequenceKeypoint.new(1, 0.15),
		})
		band.Visible = true
	else
		band.Visible = false
	end
	local f = toMap(0, front)
	frontLine.Position = UDim2.fromScale(0, f.Y)
	frontLine.BackgroundColor3 = if isFire then Color3.fromRGB(255, 220, 120) else Color3.fromRGB(235, 235, 245)
	frontLine.Visible = front > Z_MIN
	-- Chevrons marching just ahead of the front
	local t = os.clock()
	for i, c in chevrons do
		local u = (i - 0.5) / #chevrons
		local bob = (t * 1.5 + i * 0.37) % 1
		local p = toMap(X_HALF - u * WORLD_W, front - 6 - bob * 14)
		c.Position = UDim2.fromScale(p.X, p.Y)
		c.TextColor3 = color
		c.TextTransparency = bob
		c.Visible = front > Z_MIN
	end
	-- Off the circle? Point at it from the ring with the distance.
	local distance = myZ - front
	local pixels = math.abs(distance) * zoom
	if pixels > R - 14 then
		edgeArrow.Visible = true
		local above = front > myZ
		edgeArrow.Text = if above
			then `▲ {math.floor(math.abs(distance))}`
			else `▼ {math.floor(math.abs(distance))}`
		edgeArrow.Position = if above then UDim2.new(0.5, 0, 0, 14) else UDim2.new(0.5, 0, 1, -14)
		edgeArrow.TextColor3 = if isFire then Color3.fromRGB(255, 200, 120) else Color3.fromRGB(230, 230, 240)
	else
		edgeArrow.Visible = false
	end
end

local function statusText(myZ: number): (string, Color3)
	local s = waveState
	local wave = if s.waveId then WaveTypes[s.waveId] else nil
	if s.phase == "Warning" and wave and s.endsAt then
		local left = math.max(0, math.ceil(s.endsAt - workspace:GetServerTimeNow()))
		return `{wave.icon} {string.upper(wave.name)} in {left}s`, UI.Danger
	elseif s.phase == "Wave" and wave then
		local front, thickness = waveFront()
		if front and thickness then
			if myZ < 0 then
				return `{wave.icon} Passing… you're safe outside`, UI.Good
			elseif myZ >= front and myZ <= front + thickness then
				return if wave.element == "Fire" then "🔥 IN THE FIRE! SHELTER!" else "💨 IN SMOKE! CROUCH!",
					UI.Danger
			elseif myZ > front + thickness then
				return `{wave.icon} Passed you ✓`, UI.Good
			end
			return `{wave.icon} {math.floor(myZ - front)} studs away!`,
				if wave.element == "Fire" then UI.Danger else UI.Bad
		end
	elseif s.phase == "Calm" then
		return "✅ All calm: rescue pets!", UI.Good
	elseif s.phase == "Rebuild" then
		return "🏗️ New building…", UI.Bad
	end
	return "", UI.Dark
end

function MinimapController.Start()
	-- Roblox chat lives in the top-left by default; move it so the map can sit there.
	task.spawn(function()
		local chatWindow = TextChatService:WaitForChild("ChatWindowConfiguration", 10)
		if chatWindow and chatWindow:IsA("ChatWindowConfiguration") then
			chatWindow.VerticalAlignment = Enum.VerticalAlignment.Bottom
			chatWindow.HorizontalAlignment = Enum.HorizontalAlignment.Right
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "Minimap"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(14, 58)
	holder.Size = UDim2.fromOffset(SIZE, SIZE + 40)
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	-- Outer ring: thick gradient stroke + compass markers
	local ring = Instance.new("Frame")
	ring.Size = UDim2.fromOffset(SIZE, SIZE)
	ring.BackgroundColor3 = UI.Darker
	ring.Parent = holder
	UI.Corner(ring, 18)
	local ringStroke = UI.Stroke(ring, UI.White, 5)
	UI.Gradient(ringStroke, Color3.fromRGB(255, 140, 60), Color3.fromRGB(60, 150, 235))

	-- The map itself. Plain ClipsDescendants (rectangular) always works; a CanvasGroup
	-- circle mask is skipped by Roblox on some devices/graphics levels, which made the
	-- whole map spill out of its frame.
	local circle = Instance.new("Frame")
	circle.Size = UDim2.fromScale(1, 1)
	circle.BackgroundColor3 = Color3.fromRGB(28, 30, 40)
	circle.ClipsDescendants = true
	circle.Parent = ring
	UI.Corner(circle, 16)

	world = Instance.new("Frame")
	world.BackgroundTransparency = 1
	world.Parent = circle
	staticLayer = Instance.new("Frame")
	staticLayer.BackgroundTransparency = 1
	staticLayer.Size = UDim2.fromScale(1, 1)
	staticLayer.Parent = world
	dynamicLayer = Instance.new("Frame")
	dynamicLayer.BackgroundTransparency = 1
	dynamicLayer.Size = UDim2.fromScale(1, 1)
	dynamicLayer.ZIndex = 2
	dynamicLayer.Parent = world

	band = Instance.new("Frame")
	band.BorderSizePixel = 0
	band.BackgroundColor3 = FIRE_COLOR
	band.Visible = false
	band.ZIndex = 4
	band.Parent = dynamicLayer
	bandGradient = Instance.new("UIGradient")
	bandGradient.Rotation = 90
	bandGradient.Parent = band
	frontLine = Instance.new("Frame")
	frontLine.BorderSizePixel = 0
	frontLine.AnchorPoint = Vector2.new(0, 0.5)
	frontLine.Size = UDim2.new(1, 0, 0, 3)
	frontLine.Visible = false
	frontLine.ZIndex = 5
	frontLine.Parent = dynamicLayer
	for i = 1, 6 do
		local c = Instance.new("TextLabel")
		c.BackgroundTransparency = 1
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Size = UDim2.fromOffset(14, 14)
		c.Font = UI.Font
		c.TextScaled = true
		c.Text = "▼"
		c.Visible = false
		c.ZIndex = 5
		c.Parent = dynamicLayer
		chevrons[i] = c
	end

	-- You: always in the middle, the arrow turns with your character
	local arrow = Instance.new("TextLabel")
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.fromScale(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(22, 22)
	arrow.BackgroundTransparency = 1
	arrow.Font = UI.Font
	arrow.TextScaled = true
	arrow.TextColor3 = UI.Gold
	arrow.TextStrokeTransparency = 0
	arrow.Text = "▲"
	arrow.ZIndex = 10
	arrow.Parent = circle

	edgeArrow = Instance.new("TextLabel")
	edgeArrow.AnchorPoint = Vector2.new(0.5, 0.5)
	edgeArrow.Size = UDim2.fromOffset(70, 18)
	edgeArrow.BackgroundColor3 = UI.Darker
	edgeArrow.BackgroundTransparency = 0.2
	edgeArrow.Font = UI.Font
	edgeArrow.TextScaled = true
	edgeArrow.Visible = false
	edgeArrow.ZIndex = 11
	edgeArrow.Parent = circle
	UI.Round(edgeArrow)

	-- Compass badges on the ring: fire is up, the station is down
	local function badge(text: string, position: UDim2, color: Color3)
		local b = Instance.new("TextLabel")
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = position
		b.Size = UDim2.fromOffset(28, 28)
		b.BackgroundColor3 = color
		b.Font = UI.Font
		b.TextScaled = true
		b.Text = text
		b.ZIndex = 12
		b.Parent = ring
		UI.Round(b)
		UI.Stroke(b, UI.White, 2)
	end
	badge("🔥", UDim2.fromScale(0.5, 0), Color3.fromRGB(200, 70, 30))
	badge("🚒", UDim2.fromScale(0.5, 1), Color3.fromRGB(50, 110, 200))

	-- Zoom button + M key
	local zoomButton = UI.Button(ring, "🔍", Color3.fromRGB(70, 80, 110), UDim2.fromOffset(30, 30))
	zoomButton.AnchorPoint = Vector2.new(0.5, 0.5)
	zoomButton.Position = UDim2.fromScale(0.86, 0.86)
	zoomButton.ZIndex = 12
	UI.Round(zoomButton)
	local function toggleZoom()
		zoom = if zoom == ZOOM_NEAR then ZOOM_FAR else ZOOM_NEAR
		zoomButton.Text = if zoom == ZOOM_NEAR then "🔍" else "🔎"
	end
	zoomButton.Activated:Connect(toggleZoom)
	ContextActionService:BindAction("ToggleMapZoom", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			toggleZoom()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.M)

	-- Status pill under the circle
	statusPill = Instance.new("TextLabel")
	statusPill.AnchorPoint = Vector2.new(0.5, 0)
	statusPill.Position = UDim2.new(0.5, 0, 0, SIZE + 10)
	statusPill.Size = UDim2.fromOffset(SIZE + 20, 28)
	statusPill.BackgroundColor3 = UI.White
	statusPill.Font = UI.Font
	statusPill.TextScaled = true
	statusPill.TextColor3 = UI.White
	statusPill.TextStrokeTransparency = 0.5
	statusPill.Parent = holder
	UI.Round(statusPill)
	local pillGradient = UI.Gradient(statusPill, UI.Good, UI.Good)
	UI.Stroke(statusPill, UI.White, 2, 0.4)
	local pillPad = Instance.new("UIPadding")
	pillPad.PaddingLeft = UDim.new(0, 8)
	pillPad.PaddingRight = UDim.new(0, 8)
	pillPad.PaddingTop = UDim.new(0, 3)
	pillPad.PaddingBottom = UDim.new(0, 3)
	pillPad.Parent = statusPill

	-- Shrink a little on small screens (phones)
	local function rescale()
		local camera = workspace.CurrentCamera
		local height = if camera then camera.ViewportSize.Y else 800
		scale.Scale = math.clamp(height / 820, 0.6, 1)
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
	rescale()

	Remotes.WaveState.OnClientEvent:Connect(function(state: Types.WaveState)
		waveState = state
	end)
	workspace:GetAttributeChangedSignal("MazeLayout"):Connect(drawStatic)
	drawStatic()

	local lastDots = 0
	RunService.RenderStepped:Connect(function()
		local character = player.Character
		local pivot = if character then character:GetPivot() else CFrame.new(0, 0, -30)
		render(pivot.X, pivot.Z)
		local look = pivot.LookVector
		arrow.Rotation = math.deg(math.atan2(-look.X, look.Z))

		local now = os.clock()
		if now - lastDots > 0.15 then
			lastDots = now
			refreshDots()
			local text, color = statusText(pivot.Z)
			statusPill.Text = text
			pillGradient.Color = ColorSequence.new(UI.Lighten(color, 0.2), UI.Darken(color, 0.15))
			-- Shelters pulse during fire waves: that's where to go.
			local _, _, element = waveFront()
			local warnFire = (
				waveState.phase == "Warning"
				and waveState.waveId ~= nil
				and WaveTypes[waveState.waveId] ~= nil
				and WaveTypes[waveState.waveId].element == "Fire"
			) or element == "Fire"
			local pulse = if warnFire then 0.5 + 0.5 * math.sin(now * 8) else 0
			for _, room in shelters do
				room.BackgroundTransparency = if warnFire then 0.05 + pulse * 0.4 else 0.25
			end
		end
	end)
end

return MinimapController
