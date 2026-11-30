--!strict
-- Custom loading screen. Runs from ReplicatedFirst, before everything else, so it is
-- self-contained (shared modules may not have arrived yet).
-- Steps: download the game -> wait for the server to build the city/maze -> spawn.
-- Then it slides away. A safety timeout makes sure it never blocks the game.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local MIN_SECONDS = 2.5 -- show at least this long (looks better than a flash)
local MAX_SECONDS = 30 -- never block longer than this

local TIPS = {
	"💨 Smoke rises. CROUCH to breathe the clean air near the floor.",
	"🛡️ Fire coming? Get into a SHELTER and CLOSE THE DOOR.",
	"🌡️ Feel a door before opening it. Hot door = fire behind it!",
	"🛗 Never use an elevator in a fire. Take the stairs!",
	"🧯 Extinguishers are only for SMALL fires.",
	"🚨 In a real fire: GET OUT, STAY OUT, and call for help.",
	"🐾 Rarer pets are deeper inside, closer to the fire.",
}

ReplicatedFirst:RemoveDefaultLoadingScreen()

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- Plain Frame (CanvasGroup can fail to draw on some devices / the phone simulator).
local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundColor3 = Color3.new(1, 1, 1)
root.Parent = gui
local bg = Instance.new("UIGradient")
bg.Rotation = 90
bg.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(40, 14, 24)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(120, 24, 20)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 90, 20)),
})
bg.Parent = root

local function label(text: string, size: UDim2, position: UDim2, textSize: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = size
	l.Position = position
	l.Font = FONT
	l.TextSize = textSize
	l.TextWrapped = true
	l.TextColor3 = color
	l.Text = text
	l.ZIndex = 5
	l.Parent = root
	return l
end

-- Embers rising from the bottom
local embers: { Frame } = {}
for i = 1, 26 do
	local e = Instance.new("Frame")
	e.AnchorPoint = Vector2.new(0.5, 0.5)
	local px = math.random(3, 7)
	e.Size = UDim2.fromOffset(px, px)
	e.BackgroundColor3 = if i % 3 == 0 then Color3.fromRGB(255, 230, 120) else Color3.fromRGB(255, 140, 40)
	e.BorderSizePixel = 0
	e.Position = UDim2.fromScale(math.random(), 1 + math.random() * 0.2)
	e.ZIndex = 2
	e.Parent = root
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = e
	embers[i] = e
end

local truck = label("🚒", UDim2.fromOffset(90, 90), UDim2.fromScale(0.5, 0.3), 72, Color3.new(1, 1, 1))
truck.TextScaled = true
local title =
	label("FIRE RESCUE MAZE", UDim2.new(0.9, 0, 0, 60), UDim2.fromScale(0.5, 0.44), 54, Color3.fromRGB(255, 210, 70))
title.TextStrokeColor3 = Color3.fromRGB(110, 30, 0)
title.TextStrokeTransparency = 0
label(
	"Firefighter cadet training",
	UDim2.new(0.9, 0, 0, 28),
	UDim2.fromScale(0.5, 0.52),
	22,
	Color3.fromRGB(255, 225, 200)
)

-- Progress bar (the fill is revealed with a gradient mask so it stays rounded)
local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 0.5)
bar.Position = UDim2.fromScale(0.5, 0.63)
bar.Size = UDim2.new(0.5, 0, 0, 18)
bar.BackgroundColor3 = Color3.fromRGB(30, 12, 18)
bar.ZIndex = 5
bar.Parent = root
local barLimit = Instance.new("UISizeConstraint")
barLimit.MaxSize = Vector2.new(460, 18)
barLimit.MinSize = Vector2.new(220, 18)
barLimit.Parent = bar
local barCorner = Instance.new("UICorner")
barCorner.CornerRadius = UDim.new(1, 0)
barCorner.Parent = bar
local barStroke = Instance.new("UIStroke")
barStroke.Color = Color3.fromRGB(255, 200, 80)
barStroke.Thickness = 2
barStroke.Transparency = 0.3
barStroke.Parent = bar
local fill = Instance.new("Frame")
fill.Position = UDim2.fromOffset(3, 3)
fill.Size = UDim2.new(1, -6, 1, -6)
fill.BackgroundColor3 = Color3.new(1, 1, 1)
fill.BorderSizePixel = 0
fill.ZIndex = 6
fill.Parent = bar
local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(1, 0)
fillCorner.Parent = fill
local fillGradient = Instance.new("UIGradient")
fillGradient.Color = ColorSequence.new(Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 110, 30))
fillGradient.Parent = fill

local function setFill(amount: number)
	local a = math.clamp(amount, 0, 1)
	if a <= 0.001 then
		fillGradient.Transparency = NumberSequence.new(1)
	elseif a >= 0.999 then
		fillGradient.Transparency = NumberSequence.new(0)
	else
		fillGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(a, 0),
			NumberSequenceKeypoint.new(math.min(a + 0.001, 0.9995), 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end
setFill(0)

local status =
	label("Loading the game…", UDim2.new(0.8, 0, 0, 24), UDim2.fromScale(0.5, 0.69), 18, Color3.new(1, 1, 1))
local tip = label(
	TIPS[math.random(1, #TIPS)],
	UDim2.new(0.8, 0, 0, 56),
	UDim2.fromScale(0.5, 0.82),
	20,
	Color3.fromRGB(255, 235, 210)
)
local version = label("", UDim2.fromOffset(200, 20), UDim2.new(1, -110, 1, -16), 14, Color3.fromRGB(255, 200, 180))
version.TextXAlignment = Enum.TextXAlignment.Right

gui.Parent = player:WaitForChild("PlayerGui")

-- Animation: embers drift up, the truck bounces, tips rotate
local started = os.clock()
local target, shown = 0.05, 0
local anim = RunService.RenderStepped:Connect(function(dt: number)
	local t = os.clock() - started
	truck.Rotation = math.sin(t * 3) * 6
	truck.Position = UDim2.new(0.5, 0, 0.3, -math.abs(math.sin(t * 4)) * 14)
	for i, e in embers do
		local y = e.Position.Y.Scale - dt * (0.08 + (i % 5) * 0.02)
		local x = e.Position.X.Scale + math.sin(t * 2 + i) * dt * 0.02
		if y < -0.05 then
			y, x = 1.05, math.random()
		end
		e.Position = UDim2.fromScale(x, y)
		e.BackgroundTransparency = math.clamp(1 - y, 0, 0.9)
	end
	shown += (target - shown) * math.min(1, dt * 4)
	setFill(shown)
end)
task.spawn(function()
	local i = 1
	while gui.Parent do
		task.wait(4)
		i = i % #TIPS + 1
		tip.Text = TIPS[i]
	end
end)

-- Step 1: download everything
if not game:IsLoaded() then
	game.Loaded:Wait()
end
target = 0.45
local okConfig, config = pcall(function()
	-- Dynamic require (this script runs before shared modules are guaranteed to exist).
	local module = ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10)
	return (require :: any)(module)
end)
if okConfig and typeof(config) == "table" and typeof(config.Version) == "string" then
	version.Text = `v{config.Version}`
end

-- Step 2: the server builds the city and the burning building
status.Text = "Building the city… 🏗️"
local deadline = started + MAX_SECONDS
while not workspace:FindFirstChild("Maze") and os.clock() < deadline do
	task.wait(0.1)
end
target = 0.8

-- Step 3: your firefighter
status.Text = "Getting your gear on… 🧑‍🚒"
while not player.Character and os.clock() < deadline do
	task.wait(0.1)
end
target = 1
status.Text = "Ready! 🔥"
local remaining = MIN_SECONDS - (os.clock() - started)
task.wait(math.max(remaining, 0.6))

-- Slide up and away
local slide = TweenService:Create(
	root,
	TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
	{ Position = UDim2.fromScale(0, -1.05) }
)
slide:Play()
slide.Completed:Wait()
anim:Disconnect()
gui:Destroy()
