--!strict
-- Tiny helpers so UI code stays short. All UI is built in code for now;
-- it can be replaced with designed ScreenGuis later.

local UI = {}

UI.Font = Enum.Font.FredokaOne
UI.Dark = Color3.fromRGB(24, 26, 36)
UI.Good = Color3.fromRGB(46, 160, 90)
UI.Bad = Color3.fromRGB(220, 110, 30)
UI.Danger = Color3.fromRGB(210, 45, 45)
UI.Gold = Color3.fromRGB(255, 205, 60)

function UI.Corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = parent
end

function UI.Padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.Parent = parent
end

function UI.Label(parent: Instance, text: string, size: UDim2, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Font = UI.Font
	l.TextScaled = true
	l.TextWrapped = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.6
	l.Text = text
	l.Parent = parent
	return l
end

function UI.Panel(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = UI.Dark
	f.BackgroundTransparency = 0.2
	f.Parent = parent
	UI.Corner(f)
	return f
end

function UI.Button(parent: Instance, text: string, color: Color3, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.BackgroundColor3 = color
	b.Font = UI.Font
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = parent
	UI.Corner(b, 10)
	return b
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
