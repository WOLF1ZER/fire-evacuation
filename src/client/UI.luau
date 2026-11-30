--!strict
-- UI toolkit: one place for the game's look (colors, gradients, outlines, animations),
-- so every screen feels the same. All UI is built in code.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Sounds = require(script.Parent.Sounds)

local UI = {}

UI.Font = Enum.Font.FredokaOne
UI.BodyFont = Enum.Font.GothamBold
UI.Dark = Color3.fromRGB(24, 26, 38)
UI.Darker = Color3.fromRGB(15, 16, 26)
UI.Card = Color3.fromRGB(38, 42, 62)
UI.Good = Color3.fromRGB(52, 184, 100)
UI.Bad = Color3.fromRGB(235, 125, 40)
UI.Danger = Color3.fromRGB(225, 50, 50)
UI.Gold = Color3.fromRGB(255, 205, 60)
UI.Blue = Color3.fromRGB(60, 150, 235)
UI.Muted = Color3.fromRGB(150, 155, 175)
UI.White = Color3.new(1, 1, 1)

local function lighten(c: Color3, amount: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), amount)
end

local function darken(c: Color3, amount: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), amount)
end

UI.Lighten = lighten
UI.Darken = darken

-- Phones/tablets without a keyboard.
UI.Touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- How much to shrink HUD pieces on small screens (1 = full size). Phones get a bit extra.
function UI.ScreenScale(): number
	local camera = workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else 800
	local s = math.clamp(height / 820, 0.55, 1)
	return if UI.Touch then s * 0.8 else s
end

-- Scale for the thumb-sized bottom controls (extinguisher, stamina bar). They must stay
-- easy to see and tap, so they shrink only a little (never below 80%).
function UI.ButtonScale(): number
	local camera = workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else 800
	return math.clamp(height / 600, 0.8, 1)
end

-- Sizes and places a popup window: large and centred (with top/bottom margins) on phones /
-- small windows, a centred window (capped at maxSize) on bigger screens.
-- `largeSize` overrides the big-screen size (e.g. the full-screen map).
function UI.ResponsiveWindow(window: GuiObject, maxSize: Vector2, largeSize: UDim2?)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = maxSize
	limit.Parent = window
	UI.OnResize(function()
		local camera = workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 800)
		local small = viewport.X < 900 or viewport.Y < 560
		window.AnchorPoint = Vector2.new(0.5, 0.5)
		if small then
			-- Centred with a clear gap at the top and bottom (thumbs, bottom controls).
			window.Size = UDim2.fromScale(0.92, 0.84)
			window.Position = UDim2.fromScale(0.5, 0.5)
		else
			window.Size = largeSize or UDim2.fromScale(0.55, 0.72)
			window.Position = if largeSize then UDim2.fromScale(0.5, 0.5) else UDim2.fromScale(0.5, 0.53)
		end
	end)
end

-- Calls `fn` now and whenever the screen size changes.
function UI.OnResize(fn: () -> ())
	fn()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fn)
	end
end

function UI.Corner(parent: Instance, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = parent
	return c
end

function UI.Round(parent: Instance): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = parent
	return c
end

function UI.Padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.Parent = parent
end

function UI.Stroke(parent: Instance, color: Color3, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 2
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- Vertical gradient from `top` to `bottom` (rotation 90 = top to bottom).
function UI.Gradient(parent: Instance, top: Color3, bottom: Color3, rotation: number?): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

-- A scale handle for pop/hover animations (one per object).
function UI.Scale(object: GuiObject): UIScale
	local existing = object:FindFirstChildOfClass("UIScale")
	if existing then
		return existing
	end
	local s = Instance.new("UIScale")
	s.Parent = object
	return s
end

function UI.Tween(
	object: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
): Tween
	local t = TweenService:Create(
		object,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

-- Springy "pop in" from small to normal size.
function UI.Pop(object: GuiObject, from: number?)
	local s = UI.Scale(object)
	s.Scale = from or 0.6
	UI.Tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Hover grows the button a little, pressing squishes it, clicking plays a sound.
function UI.Interactive(button: GuiButton)
	local s = UI.Scale(button)
	button.MouseEnter:Connect(function()
		UI.Tween(s, 0.15, { Scale = 1.06 })
	end)
	button.MouseLeave:Connect(function()
		UI.Tween(s, 0.15, { Scale = 1 })
	end)
	button.MouseButton1Down:Connect(function()
		UI.Tween(s, 0.08, { Scale = 0.93 })
	end)
	button.MouseButton1Up:Connect(function()
		UI.Tween(s, 0.2, { Scale = 1.04 }, Enum.EasingStyle.Back)
	end)
	button.Activated:Connect(function()
		Sounds.Play("Click")
	end)
end

function UI.Label(parent: Instance, text: string, size: UDim2, color: Color3?, maxTextSize: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Font = UI.Font
	l.TextScaled = true
	l.TextWrapped = true
	l.TextColor3 = color or UI.White
	l.TextStrokeTransparency = 0.7
	l.Text = text
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxTextSize or 36
	limit.Parent = l
	l.Parent = parent
	return l
end

-- Dark rounded panel with a soft gradient and outline.
function UI.Panel(parent: Instance, name: string, color: Color3?): Frame
	local base = color or UI.Dark
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = UI.White
	f.BackgroundTransparency = 0.08
	f.BorderSizePixel = 0
	f.Parent = parent
	UI.Corner(f, 14)
	UI.Gradient(f, lighten(base, 0.08), darken(base, 0.15))
	UI.Stroke(f, lighten(base, 0.35), 2, 0.4)
	return f
end

-- Glossy button: gradient fill, dark outline, hover/press animation and click sound.
function UI.Button(parent: Instance, text: string, color: Color3, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.BackgroundColor3 = UI.White
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	b.Text = "" -- text lives in a child label: a button's UIGradient would tint its own text
	b.Parent = parent
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = UI.Font
	label.TextScaled = true
	label.TextColor3 = UI.White
	label.TextStrokeTransparency = 0.5
	label.Text = text
	label.ZIndex = b.ZIndex
	label.Parent = b
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 30
	limit.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	UI.Corner(b, 12)
	UI.SetButtonColor(b, color)
	UI.Interactive(b)
	return b
end

-- Change the text of a button made by UI.Button.
function UI.SetButtonText(b: GuiObject, text: string)
	local label = b:FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

-- Recolor a button made by UI.Button (gradient + outline).
function UI.SetButtonColor(b: GuiObject, color: Color3)
	local g = b:FindFirstChildOfClass("UIGradient") or UI.Gradient(b, color, color)
	g.Color = ColorSequence.new(lighten(color, 0.25), darken(color, 0.12))
	local s = b:FindFirstChildOfClass("UIStroke") or UI.Stroke(b, color, 2.5)
	s.Color = darken(color, 0.45)
end

-- A cross drawn with two white bars (works with every font, unlike the "✕" character).
-- `size` is the cross size relative to the parent (0..1).
function UI.Cross(parent: GuiObject, size: number?): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Cross"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(size or 0.5, size or 0.5)
	holder.ZIndex = parent.ZIndex + 1
	holder.Parent = parent
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = holder
	for _, angle in { 45, -45 } do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.new(1.2, 0, 0.2, 0)
		bar.Rotation = angle
		bar.BackgroundColor3 = UI.White
		bar.BorderSizePixel = 0
		bar.ZIndex = holder.ZIndex
		bar.Parent = holder
		UI.Round(bar)
		UI.Stroke(bar, Color3.fromRGB(110, 20, 20), 1.5, 0.3)
	end
	return holder
end

-- Round red close button with a drawn cross.
function UI.CloseButton(parent: Instance, pixels: number): TextButton
	local b = UI.Button(parent, "", UI.Danger, UDim2.fromOffset(pixels, pixels))
	UI.Round(b)
	UI.Cross(b, 0.5)
	return b
end

-- Shows only part of a full-size, rounded fill by making the rest transparent with its
-- UIGradient. The fill keeps the exact rounded shape of its bar at every level, so it
-- never pokes out of the border when it gets small (resizing a rounded frame does).
--   horizontal (Rotation 0): visible from the left up to `amount`
--   vertical (Rotation 90, fromBottom): visible from the bottom up to `amount`
function UI.MaskFill(gradient: UIGradient, amount: number, fromBottom: boolean?)
	local a = math.clamp(amount, 0, 1)
	gradient.Rotation = if fromBottom then 90 else 0
	if a <= 0.001 then
		gradient.Transparency = NumberSequence.new(1)
	elseif a >= 0.999 then
		gradient.Transparency = NumberSequence.new(0)
	elseif fromBottom then
		local edge = 1 - a -- top-to-bottom: transparent above the edge
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(math.max(edge - 0.001, 0.0005), 1),
			NumberSequenceKeypoint.new(edge, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
	else
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(a, 0),
			NumberSequenceKeypoint.new(math.min(a + 0.001, 0.9995), 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

-- A thin progress bar; returns the fill frame (set its Size.X.Scale).
function UI.Bar(parent: Instance, size: UDim2, color: Color3): (Frame, Frame)
	local back = Instance.new("Frame")
	back.Size = size
	back.BackgroundColor3 = UI.Darker
	back.BorderSizePixel = 0
	back.Parent = parent
	UI.Round(back)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = UI.White
	fill.BorderSizePixel = 0
	fill.Parent = back
	UI.Round(fill)
	UI.Gradient(fill, lighten(color, 0.3), color)
	return back, fill
end

-- Small red "!" bubble in the corner of a button.
function UI.Badge(parent: GuiObject): TextLabel
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -6, 0, 6)
	badge.Size = UDim2.fromOffset(24, 24)
	badge.BackgroundColor3 = UI.Danger
	badge.Font = UI.Font
	badge.TextScaled = true
	badge.TextColor3 = UI.White
	badge.Text = "!"
	badge.Visible = false
	badge.ZIndex = 5
	badge.Parent = parent
	UI.Round(badge)
	UI.Stroke(badge, UI.White, 2)
	return badge
end

function UI.Short(n: number): string
	n = math.floor(n)
	if n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(n)
end

return UI
