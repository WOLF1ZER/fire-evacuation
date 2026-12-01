--!strict
-- Maps. Two views drawn by the same code:
--   * Minimap: a rounded square in the top-left corner that follows you (fire always up)
--     and never scrolls past the map's edges, so it always fills its frame.
--     🔍 button = zoom in/out. Click it (or press M) to open the big map.
--   * Big map: the whole building on (almost) the full screen, with a legend.
--     Close with ✕, M or Esc.
-- Both show walls, 🛡️ shelters (pulse during fire waves), 🛗 elevator traps, the triage
-- pad, fires, players, you, and the moving wave (band with a
-- bright front edge and ▼ chevrons). Roblox chat is moved to the bottom-right to make room.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage.Shared.Config)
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

local SIZE = 190 -- minimap size in pixels (before screen scaling)
local TOP = 6 -- distance from the top of the screen (below Roblox's top bar)
-- Map content is drawn INSIDE the rounded frame, inset by this many pixels. Roblox clips
-- children to a plain rectangle (not to rounded corners), so drawing up to the edge
-- made the map poke out at the corners. 6px clears a 16px corner radius.
local INSET = 6
local VIEW = SIZE - 2 * INSET -- visible map area of the minimap
local ZOOM_NEAR = VIEW / 200 -- pixels per stud: ~200 studs across
local ZOOM_FAR = VIEW / WORLD_H -- the whole map fits

local WALL = Color3.fromRGB(235, 235, 245)
local FIRE_COLOR = Color3.fromRGB(255, 90, 30)
local SMOKE_COLOR = Color3.fromRGB(150, 150, 165)

local MinimapController = {}

type View = {
	clip: Frame, -- the visible window (clips everything inside)
	world: Frame, -- the whole map; positioned/sized inside `clip`
	static: Frame,
	dynamic: Frame,
	band: Frame,
	bandGradient: UIGradient,
	frontLine: Frame,
	chevrons: { TextLabel },
	dots: { Frame },
	shelters: { Frame },
	you: TextLabel,
	iconSize: number,
	dotScale: number,
}

local waveState: Types.WaveState = { phase = "Calm", waveNumber = 0 }

-- World position -> map scale position (0..1). World -X is on the right (view from the street).
local function toMap(x: number, z: number): Vector2
	return Vector2.new((X_HALF - x) / WORLD_W, 1 - (z - Z_MIN) / WORLD_H)
end

-- Drawing helpers ------------------------------------------------------------------------------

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

-- Wall segment (horizontal when z1 == z2, vertical when x1 == x2).
local function line(parent: Instance, x1: number, z1: number, x2: number, z2: number, thickness: number)
	local a, b = toMap(x1, z1), toMap(x2, z2)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = WALL
	if z1 == z2 then
		f.AnchorPoint = Vector2.new(0, 0.5)
		f.Position = UDim2.fromScale(math.min(a.X, b.X), a.Y)
		f.Size = UDim2.new(math.abs(a.X - b.X), thickness, 0, thickness)
	else
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.fromScale(a.X, math.min(a.Y, b.Y))
		f.Size = UDim2.new(0, thickness, math.abs(a.Y - b.Y), thickness)
	end
	f.ZIndex = 2
	f.Parent = parent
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

-- Views ------------------------------------------------------------------------------------------

-- An invisible clipping area inset inside a rounded frame (see INSET).
local function inset(frame: Frame): Frame
	local inner = Instance.new("Frame")
	inner.Name = "Inset"
	inner.BackgroundTransparency = 1
	inner.Position = UDim2.fromOffset(INSET, INSET)
	inner.Size = UDim2.new(1, -2 * INSET, 1, -2 * INSET)
	inner.ClipsDescendants = true
	inner.ZIndex = frame.ZIndex
	inner.Parent = frame
	return inner
end

local function newView(clip: Frame, iconSize: number, dotScale: number, youInWorld: boolean): View
	local world = Instance.new("Frame")
	world.BackgroundTransparency = 1
	world.Size = UDim2.fromScale(1, 1)
	world.Parent = clip
	local static = Instance.new("Frame")
	static.BackgroundTransparency = 1
	static.Size = UDim2.fromScale(1, 1)
	static.Parent = world
	local dynamic = Instance.new("Frame")
	dynamic.BackgroundTransparency = 1
	dynamic.Size = UDim2.fromScale(1, 1)
	dynamic.ZIndex = 2
	dynamic.Parent = world

	local band = Instance.new("Frame")
	band.BorderSizePixel = 0
	band.Visible = false
	band.ZIndex = 4
	band.Parent = dynamic
	local bandGradient = Instance.new("UIGradient")
	bandGradient.Rotation = 90
	-- Bright at the front (bottom edge, moving toward the street), fading behind it.
	bandGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85),
		NumberSequenceKeypoint.new(0.75, 0.45),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	bandGradient.Parent = band
	local frontLine = Instance.new("Frame")
	frontLine.BorderSizePixel = 0
	frontLine.AnchorPoint = Vector2.new(0, 0.5)
	frontLine.Size = UDim2.new(1, 0, 0, 3)
	frontLine.Visible = false
	frontLine.ZIndex = 5
	frontLine.Parent = dynamic
	local chevrons: { TextLabel } = {}
	for i = 1, 6 do
		local c = Instance.new("TextLabel")
		c.BackgroundTransparency = 1
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Size = UDim2.fromOffset(iconSize, iconSize)
		c.Font = UI.Font
		c.TextScaled = true
		c.Text = "▼"
		c.Visible = false
		c.ZIndex = 5
		c.Parent = dynamic
		chevrons[i] = c
	end

	-- You: in the minimap the arrow stays in the middle; on the big map it moves.
	local you = Instance.new("TextLabel")
	you.AnchorPoint = Vector2.new(0.5, 0.5)
	you.Position = UDim2.fromScale(0.5, 0.5)
	you.Size = UDim2.fromOffset(iconSize + 8, iconSize + 8)
	you.BackgroundTransparency = 1
	you.Font = UI.Font
	you.TextScaled = true
	you.TextColor3 = UI.Gold
	you.TextStrokeTransparency = 0
	you.Text = "▲"
	you.ZIndex = 10
	you.Parent = if youInWorld then dynamic else clip

	return {
		clip = clip,
		world = world,
		static = static,
		dynamic = dynamic,
		band = band,
		bandGradient = bandGradient,
		frontLine = frontLine,
		chevrons = chevrons,
		dots = {},
		shelters = {},
		you = you,
		iconSize = iconSize,
		dotScale = dotScale,
	}
end

local function drawStatic(view: View)
	local layer = view.static
	layer:ClearAllChildren()
	table.clear(view.shelters)
	local s = view.iconSize
	-- Street, station and the building floor (glowing toward the fire)
	local street = rect(layer, -X_HALF, Z_MIN, X_HALF, 0, UI.White)
	UI.Gradient(street, Color3.fromRGB(60, 62, 72), Color3.fromRGB(95, 45, 45))
	rect(layer, -X_HALF, -26, X_HALF, -4, Color3.fromRGB(38, 40, 46))
	local pad = toMap(0, -15)
	local padDot = Instance.new("Frame")
	padDot.AnchorPoint = Vector2.new(0.5, 0.5)
	padDot.Position = UDim2.fromScale(pad.X, pad.Y)
	padDot.Size = UDim2.fromOffset(s + 4, s + 4)
	padDot.BackgroundColor3 = UI.Gold
	padDot.ZIndex = 3
	padDot.Parent = layer
	UI.Round(padDot)
	UI.Stroke(padDot, UI.White, 2)
	icon(layer, "🐾", 0, -15, s - 2)
	icon(layer, "🚒", 0, Z_MIN + 12, s + 4)
	local floor = rect(layer, -MAZE_HALF, 0, MAZE_HALF, Z_MAX, UI.White)
	UI.Gradient(floor, Color3.fromRGB(120, 50, 30), Color3.fromRGB(40, 44, 60))
	icon(layer, "🔥", MAZE_HALF * 0.6, Z_MAX - 8, s + 2)
	icon(layer, "🔥", -MAZE_HALF * 0.6, Z_MAX - 8, s + 2)
	icon(layer, "🔥", 0, Z_MAX - 8, s + 2)

	local layout = workspace:GetAttribute("MazeLayout")
	if typeof(layout) ~= "string" or #layout < W * D * 2 then
		return
	end
	local thickness = if view.iconSize > 14 then 3 else 2
	for y = 1, D do
		for x = 1, W do
			local i = (y - 1) * W + x
			local bits = tonumber(string.sub(layout, i * 2 - 1, i * 2 - 1), 16) or 0
			local kind = string.sub(layout, i * 2, i * 2)
			local x0, x1 = (x - 1) * CS - MAZE_HALF, x * CS - MAZE_HALF
			local z0, z1 = (y - 1) * CS, y * CS
			if kind == "s" then
				local room = rect(layer, x0 + 2, z0 + 2, x1 - 2, z1 - 2, Color3.fromRGB(60, 210, 110), 0.25)
				UI.Corner(room, 4)
				table.insert(view.shelters, room)
				icon(layer, "🛡️", (x0 + x1) / 2, (z0 + z1) / 2, s)
			elseif kind == "e" then
				local room = rect(layer, x0 + 2, z0 + 2, x1 - 2, z1 - 2, Color3.fromRGB(160, 90, 230), 0.3)
				UI.Corner(room, 4)
				icon(layer, "🛗", (x0 + x1) / 2, (z0 + z1) / 2, s)
			end
			if bit32.band(bits, 1) == 0 then
				line(layer, x0, z1, x1, z1, thickness)
			end
			if bit32.band(bits, 4) == 0 then
				line(layer, x1, z0, x1, z1, thickness)
			end
			if x == 1 and bit32.band(bits, 8) == 0 then
				line(layer, x0, z0, x0, z1, thickness)
			end
			if y == 1 and bit32.band(bits, 2) == 0 then
				line(layer, x0, z0, x1, z0, thickness)
			end
		end
	end
end

local function dot(view: View, index: number, x: number, z: number, color: Color3, size: number, outline: Color3)
	local f = view.dots[index]
	if not f then
		local made = Instance.new("Frame")
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.BorderSizePixel = 0
		made.ZIndex = 6
		made.Parent = view.dynamic
		UI.Round(made)
		UI.Stroke(made, Color3.new(0, 0, 0), 1.5, 0.2).Name = "Outline"
		view.dots[index] = made
		f = made
	end
	local p = toMap(x, z)
	f.Position = UDim2.fromScale(p.X, p.Y)
	local px = math.floor(size * view.dotScale)
	f.Size = UDim2.fromOffset(px, px)
	f.BackgroundColor3 = color
	local stroke = f:FindFirstChild("Outline") :: UIStroke
	stroke.Color = outline
	f.Visible = true
end

local function refreshDots(view: View)
	local n = 0
	local flares = workspace:FindFirstChild("Flares")
	if flares then
		for _, flare in flares:GetChildren() do
			if flare:IsA("BasePart") then
				n += 1
				local big = flare.Name == "BigFire"
				dot(
					view,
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
			dot(view, n, pos.X, pos.Z, Color3.fromRGB(90, 180, 255), 9, UI.White)
		end
	end
	for i = n + 1, #view.dots do
		view.dots[i].Visible = false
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

local function renderWave(view: View)
	local front, thickness, element = waveFront()
	if not (front and thickness and element) then
		view.band.Visible = false
		view.frontLine.Visible = false
		for _, c in view.chevrons do
			c.Visible = false
		end
		return
	end
	local isFire = element == "Fire"
	local color = if isFire then FIRE_COLOR else SMOKE_COLOR
	local zLow, zHigh = math.max(front, Z_MIN), math.min(front + thickness, Z_MAX)
	if zHigh > zLow then
		local top, bottom = toMap(0, zHigh), toMap(0, zLow)
		view.band.Position = UDim2.fromScale(0, top.Y)
		view.band.Size = UDim2.fromScale(1, bottom.Y - top.Y)
		view.band.BackgroundColor3 = color
		view.band.Visible = true
	else
		view.band.Visible = false
	end
	local f = toMap(0, front)
	view.frontLine.Position = UDim2.fromScale(0, f.Y)
	view.frontLine.BackgroundColor3 = if isFire then Color3.fromRGB(255, 220, 120) else Color3.fromRGB(235, 235, 245)
	view.frontLine.Visible = front > Z_MIN
	local t = os.clock()
	for i, c in view.chevrons do
		local u = (i - 0.5) / #view.chevrons
		local bob = (t * 1.5 + i * 0.37) % 1
		local p = toMap(X_HALF - u * WORLD_W, front - 6 - bob * 14)
		c.Position = UDim2.fromScale(p.X, p.Y)
		c.TextColor3 = color
		c.TextTransparency = bob
		c.Visible = front > Z_MIN
	end
end

local function pulseShelters(view: View, now: number)
	local s = waveState
	local _, _, element = waveFront()
	local warned = if s.phase == "Warning" and s.waveId then WaveTypes[s.waveId] else nil
	local fire = element == "Fire" or (warned ~= nil and warned.element == "Fire")
	local pulse = if fire then 0.5 + 0.5 * math.sin(now * 8) else 0
	for _, room in view.shelters do
		room.BackgroundTransparency = if fire then 0.05 + pulse * 0.4 else 0.25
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
				return "✅ You're safe outside", UI.Good
			elseif myZ >= front and myZ <= front + thickness then
				return if wave.element == "Fire" then "🔥 SHELTER NOW!" else "💨 CROUCH NOW!", UI.Danger
			elseif myZ > front + thickness then
				return "✅ Wave passed you", UI.Good
			end
			return `{wave.icon} {math.floor(myZ - front)} studs away`,
				if wave.element == "Fire" then UI.Danger else UI.Bad
		end
	elseif s.phase == "Calm" then
		return "✅ Calm: rescue pets!", UI.Good
	elseif s.phase == "Rebuild" then
		return "🏗️ New building…", UI.Bad
	end
	return "", UI.Dark
end

-- Status pill: coloured background + a separate white label (a UIGradient would tint the
-- label's own text), fixed readable text size; grows taller for a second line.
local function pill(parent: Instance, size: UDim2, textSize: number): (Frame, TextLabel, UIGradient)
	local f = Instance.new("Frame")
	f.Size = size
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.BackgroundColor3 = UI.White
	f.Parent = parent
	UI.Corner(f, 13)
	local gradient = UI.Gradient(f, UI.Good, UI.Good)
	UI.Stroke(f, UI.White, 2, 0.4)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = f
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Font = UI.Font
	label.TextSize = textSize
	label.TextWrapped = true
	label.TextColor3 = UI.White
	label.TextStrokeTransparency = 0.45
	label.Parent = f
	return f, label, gradient
end

-- Controller -----------------------------------------------------------------------------------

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
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 8 -- the big map covers the HUD
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Minimap -----------------------------------------------------------------------------------
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(12, TOP)
	holder.Size = UDim2.fromOffset(SIZE, SIZE + 36)
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(SIZE, SIZE)
	frame.BackgroundColor3 = UI.Darker
	frame.Parent = holder
	UI.Corner(frame, 18)
	local frameStroke = UI.Stroke(frame, UI.White, 4)
	UI.Gradient(frameStroke, Color3.fromRGB(255, 140, 60), Color3.fromRGB(60, 150, 235))

	local clip = Instance.new("Frame")
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundColor3 = Color3.fromRGB(28, 30, 40)
	clip.ClipsDescendants = true -- rectangular clipping works on every device
	clip.Parent = frame
	UI.Corner(clip, 16)
	local mini = newView(inset(clip), 12, 1, false)

	-- Off-map wave arrow (minimap only)
	local edgeArrow = Instance.new("TextLabel")
	edgeArrow.AnchorPoint = Vector2.new(0.5, 0.5)
	edgeArrow.Size = UDim2.fromOffset(70, 18)
	edgeArrow.BackgroundColor3 = UI.Darker
	edgeArrow.BackgroundTransparency = 0.2
	edgeArrow.Font = UI.Font
	edgeArrow.TextScaled = true
	edgeArrow.Visible = false
	edgeArrow.ZIndex = 11
	edgeArrow.Parent = mini.clip
	UI.Round(edgeArrow)

	-- Click anywhere on the minimap to open the big map
	local openButton = Instance.new("TextButton")
	openButton.BackgroundTransparency = 1
	openButton.Size = UDim2.fromScale(1, 1)
	openButton.Text = ""
	openButton.ZIndex = 20
	openButton.Parent = frame

	local zoom = ZOOM_NEAR
	local zoomButton = UI.Button(frame, "🔍", Color3.fromRGB(70, 80, 110), UDim2.fromOffset(30, 30))
	zoomButton.AnchorPoint = Vector2.new(1, 1)
	zoomButton.Position = UDim2.new(1, -6, 1, -6)
	zoomButton.ZIndex = 21
	UI.Round(zoomButton)
	zoomButton.Activated:Connect(function()
		zoom = if zoom == ZOOM_NEAR then ZOOM_FAR else ZOOM_NEAR
		UI.SetButtonText(zoomButton, if zoom == ZOOM_NEAR then "🔍" else "🔎")
	end)

	local hint = Instance.new("TextLabel")
	hint.AnchorPoint = Vector2.new(0, 0)
	hint.Position = UDim2.fromOffset(6, 6)
	hint.Size = UDim2.fromOffset(74, 18)
	hint.BackgroundColor3 = UI.Darker
	hint.BackgroundTransparency = 0.25
	hint.Font = UI.Font
	hint.TextScaled = true
	hint.TextColor3 = UI.White
	hint.Text = "🗺️ M = big"
	hint.ZIndex = 21
	hint.Parent = frame
	UI.Round(hint)

	local miniPill, miniPillText, miniPillGradient = pill(holder, UDim2.fromOffset(SIZE, 0), 14)
	miniPill.Position = UDim2.fromOffset(0, SIZE + 8)

	-- Big map ------------------------------------------------------------------------------------
	local backdrop = Instance.new("TextButton") -- a button so clicks don't fall through
	backdrop.AutoButtonColor = false
	backdrop.Text = ""
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 1 -- no dark layer; still catches clicks outside the map
	backdrop.Visible = false
	backdrop.ZIndex = 50
	backdrop.Parent = gui

	local bigPanel = UI.Panel(backdrop, "BigMap")
	bigPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	bigPanel.Position = UDim2.fromScale(0.5, 0.5)
	bigPanel.BackgroundTransparency = 0 -- solid: nothing shows through
	-- A clearly visible outer border (the default panel outline is too faint on dark scenes)
	local bigPanelStroke = bigPanel:FindFirstChildOfClass("UIStroke")
	if bigPanelStroke then
		bigPanelStroke.Color = Color3.fromRGB(255, 200, 90)
		bigPanelStroke.Thickness = 3
		bigPanelStroke.Transparency = 0.1
	end
	bigPanel.ZIndex = 51

	local title = UI.Label(bigPanel, "🗺️ MAP", UDim2.new(1, -80, 0, 34), UI.White, 32)
	title.Position = UDim2.fromOffset(14, 8)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 52
	local close = UI.CloseButton(bigPanel, 40)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 6)
	close.ZIndex = 53

	-- Map area keeps the world's proportions, centred in the panel
	local area = Instance.new("Frame")
	area.BackgroundTransparency = 1
	-- (position and size are set by layoutBig below)
	area.ZIndex = 52
	area.Parent = bigPanel
	local bigFrame = Instance.new("Frame")
	bigFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	bigFrame.Position = UDim2.fromScale(0.5, 0.5)
	bigFrame.Size = UDim2.fromScale(1, 1)
	bigFrame.BackgroundColor3 = Color3.fromRGB(28, 30, 40)
	bigFrame.ClipsDescendants = true
	bigFrame.ZIndex = 52
	bigFrame.Parent = area
	UI.Corner(bigFrame, 14)
	local bigInner = inset(bigFrame)
	UI.Stroke(bigFrame, UI.White, 3, 0.3)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = WORLD_W / WORLD_H
	aspect.Parent = bigFrame
	local big = newView(bigInner, 20, 1.6, true)

	-- Legend + status on the right side of the big map
	-- Legend card: its own box with a border, same top and height as the map frame.
	local legendCard = Instance.new("Frame")
	legendCard.BackgroundColor3 = Color3.fromRGB(28, 30, 40)
	legendCard.ZIndex = 52
	legendCard.Parent = bigPanel
	UI.Corner(legendCard, 14)
	UI.Stroke(legendCard, UI.White, 3, 0.3)
	local side = Instance.new("ScrollingFrame") -- scrolls on small screens
	side.Position = UDim2.fromOffset(10, 10)
	side.Size = UDim2.new(1, -16, 1, -20)
	side.BackgroundTransparency = 1
	side.BorderSizePixel = 0
	side.ScrollBarThickness = 4
	side.ScrollBarImageColor3 = UI.Muted
	side.CanvasSize = UDim2.new()
	side.AutomaticCanvasSize = Enum.AutomaticSize.Y
	side.ZIndex = 53
	side.Parent = legendCard
	local sidePad = Instance.new("UIPadding")
	sidePad.PaddingBottom = UDim.new(0, 12) -- room after the last legend row
	sidePad.PaddingRight = UDim.new(0, 6) -- room for the scrollbar
	sidePad.Parent = side
	local sideLayout = Instance.new("UIListLayout")
	sideLayout.Padding = UDim.new(0, 6)
	sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sideLayout.Parent = side
	local bigPill, bigPillText, bigPillGradient = pill(side, UDim2.new(1, 0, 0, 0), 16)
	bigPill.ZIndex = 53
	bigPill.LayoutOrder = 0
	-- Legend: grouped rows, each a dark card with a round coloured icon and white text.
	type LegendItem = { icon: string, color: Color3, text: string, dot: boolean? }
	local sections: { { title: string, items: { LegendItem } } } = {
		{
			title = "YOU & PLAYERS",
			items = {
				{ icon = "▲", color = UI.Gold, text = "You" },
				{ icon = "", color = Color3.fromRGB(90, 180, 255), text = "Other players", dot = true },
			},
		},
		{
			title = "SAFE",
			items = {
				{ icon = "🛡️", color = Color3.fromRGB(60, 200, 110), text = "Shelter: close the door!" },
			},
		},
		{
			title = "DANGER",
			items = {
				{ icon = "🛗", color = Color3.fromRGB(160, 90, 230), text = "Elevator = trap" },
				{ icon = "", color = Color3.fromRGB(255, 170, 40), text = "Small fire: spray it", dot = true },
				{ icon = "", color = Color3.fromRGB(255, 50, 20), text = "Big fire: go around", dot = true },
			},
		},
		{
			title = "GOAL",
			items = {
				{ icon = "🐾", color = UI.Gold, text = "Pet triage (drop-off)" },
			},
		},
	}
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local legendTitle = Instance.new("TextLabel")
	legendTitle.BackgroundTransparency = 1
	legendTitle.Size = UDim2.new(1, 0, 0, 24)
	legendTitle.Font = UI.Font
	legendTitle.TextSize = 20
	legendTitle.TextColor3 = UI.White
	legendTitle.TextXAlignment = Enum.TextXAlignment.Left
	legendTitle.Text = "📖 Legend"
	legendTitle.ZIndex = 53
	legendTitle.LayoutOrder = nextOrder()
	legendTitle.Parent = side
	for _, section in sections do
		local heading = Instance.new("TextLabel")
		heading.BackgroundTransparency = 1
		heading.Size = UDim2.new(1, 0, 0, 16)
		heading.Font = UI.Font
		heading.TextSize = 13
		heading.TextColor3 = UI.Muted
		heading.TextXAlignment = Enum.TextXAlignment.Left
		heading.Text = section.title
		heading.ZIndex = 53
		heading.LayoutOrder = nextOrder()
		heading.Parent = side
		for _, item in section.items do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 34)
			row.BackgroundColor3 = UI.Card
			row.BackgroundTransparency = 0.1
			row.ZIndex = 53
			row.LayoutOrder = nextOrder()
			row.Parent = side
			UI.Corner(row, 10)
			UI.Stroke(row, item.color, 1.5, 0.55)
			local swatch = Instance.new("TextLabel")
			swatch.AnchorPoint = Vector2.new(0, 0.5)
			swatch.Position = UDim2.new(0, 5, 0.5, 0)
			local px = if item.dot then 14 else 24
			swatch.Size = UDim2.fromOffset(px, px)
			swatch.BackgroundColor3 = if item.dot then item.color else UI.Darken(item.color, 0.35)
			swatch.Font = UI.Font
			swatch.TextScaled = true
			swatch.TextColor3 = item.color
			swatch.Text = item.icon
			swatch.ZIndex = 54
			swatch.Parent = row
			UI.Round(swatch)
			UI.Stroke(swatch, if item.dot then UI.White else item.color, if item.dot then 1.5 else 2)
			if item.dot then
				swatch.Position = UDim2.new(0, 10, 0.5, 0)
			end
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Position = UDim2.fromOffset(36, 0)
			label.Size = UDim2.new(1, -40, 1, 0)
			label.Font = UI.Font
			label.TextSize = 15
			label.TextWrapped = true
			label.TextColor3 = UI.White
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.Text = item.text
			label.ZIndex = 54
			label.Parent = row
		end
	end
	-- Window fits its content: [pad][map at its real proportions][gap][legend][pad],
	-- centred, with a title row on top. Shrinks the map if the screen is too narrow.
	local PAD, TITLE, GAP, LEGEND_W = 16, 54, 16, 230
	local function layoutBig()
		local camera = workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 800)
		local small = viewport.X < 900 or viewport.Y < 560
		local maxH = viewport.Y * (if small then 0.84 else 0.86)
		local maxW = viewport.X * (if small then 0.94 else 0.9)
		local ratio = WORLD_W / WORLD_H
		local mapH = maxH - TITLE - PAD
		local mapW = mapH * ratio
		local fixed = PAD + GAP + LEGEND_W + PAD
		if mapW + fixed > maxW then
			mapW = maxW - fixed
			mapH = mapW / ratio
		end
		bigPanel.Size = UDim2.fromOffset(mapW + fixed, mapH + TITLE + PAD)
		area.Position = UDim2.fromOffset(PAD, TITLE)
		area.Size = UDim2.fromOffset(mapW, mapH)
		legendCard.Position = UDim2.fromOffset(PAD + mapW + GAP, TITLE)
		legendCard.Size = UDim2.fromOffset(LEGEND_W, mapH)
	end
	UI.OnResize(layoutBig)

	local bigOpen = false
	local function setBig(open: boolean)
		bigOpen = open
		backdrop.Visible = open
		if open then
			local name = workspace:GetAttribute("ThemeName")
			title.Text = if typeof(name) == "string" then `🗺️ {name}` else "🗺️ MAP"
			UI.Pop(bigPanel, 0.85)
		end
	end
	openButton.Activated:Connect(function()
		setBig(true)
	end)
	close.Activated:Connect(function()
		setBig(false)
	end)
	backdrop.Activated:Connect(function()
		setBig(false)
	end)
	ContextActionService:BindAction("ToggleBigMap", function(_, inputState, input)
		if inputState == Enum.UserInputState.Begin then
			if input.KeyCode == Enum.KeyCode.M then
				setBig(not bigOpen)
			elseif bigOpen then -- Escape
				setBig(false)
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.M, Enum.KeyCode.Escape)

	-- Shrink on small screens (phones). Menu buttons sit right under the minimap
	-- (MenuController uses the same numbers).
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

	-- Data + drawing ---------------------------------------------------------------------------
	Remotes.WaveState.OnClientEvent:Connect(function(state: Types.WaveState)
		waveState = state
	end)
	local function redrawStatic()
		drawStatic(mini)
		drawStatic(big)
	end
	workspace:GetAttributeChangedSignal("MazeLayout"):Connect(redrawStatic)
	redrawStatic()

	local lastSlow = 0
	RunService.RenderStepped:Connect(function()
		local character = player.Character
		local pivot = if character then character:GetPivot() else CFrame.new(0, 0, -30)
		local myX, myZ = pivot.X, pivot.Z
		local look = pivot.LookVector
		local heading = math.deg(math.atan2(-look.X, look.Z))

		-- Minimap: follow you, but never scroll past the map's edges, so the map always
		-- fills the frame. Near an edge your arrow moves instead. If the map is smaller
		-- than the frame (zoomed out) it is simply centred.
		local wPx, hPx = WORLD_W * zoom, WORLD_H * zoom
		mini.world.Size = UDim2.fromOffset(wPx, hPx)
		local me = toMap(myX, myZ)
		local function axis(mapPx: number, mine: number): number
			if mapPx <= VIEW then
				return (VIEW - mapPx) / 2
			end
			return math.clamp(VIEW / 2 - mine * mapPx, VIEW - mapPx, 0)
		end
		local offsetX, offsetY = axis(wPx, me.X), axis(hPx, me.Y)
		mini.world.Position = UDim2.fromOffset(offsetX, offsetY)
		mini.you.Position = UDim2.fromOffset(
			math.clamp(offsetX + me.X * wPx, 8, VIEW - 8),
			math.clamp(offsetY + me.Y * hPx, 8, VIEW - 8)
		)
		mini.you.Rotation = heading
		renderWave(mini)

		-- Wave front outside the frame? Point at it from the edge, with the distance.
		local front = waveFront()
		local frontY = if front then offsetY + toMap(0, front).Y * hPx else 0
		if front and (frontY < 14 or frontY > VIEW - 14) then
			local above = frontY < 14
			edgeArrow.Text = `{if above then "▲" else "▼"} {math.floor(math.abs(myZ - front))}`
			edgeArrow.Position = if above then UDim2.new(0.5, 0, 0, 14) else UDim2.new(0.5, 0, 1, -14)
			edgeArrow.Visible = true
		else
			edgeArrow.Visible = false
		end

		-- Big map: you move on it
		if bigOpen then
			big.you.Position = UDim2.fromScale(me.X, me.Y)
			big.you.Rotation = heading
			renderWave(big)
		end

		local now = os.clock()
		if now - lastSlow > 0.15 then
			lastSlow = now
			refreshDots(mini)
			pulseShelters(mini, now)
			if bigOpen then
				refreshDots(big)
				pulseShelters(big, now)
			end
			local text, color = statusText(myZ)
			local seq = ColorSequence.new(UI.Lighten(color, 0.2), UI.Darken(color, 0.15))
			miniPillText.Text = text
			miniPillGradient.Color = seq
			bigPillText.Text = text
			bigPillGradient.Color = seq
		end
	end)
end

return MinimapController
