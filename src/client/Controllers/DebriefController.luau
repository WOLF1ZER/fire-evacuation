--!strict
-- End-of-round screen: stars, XP, what you did well and what to do next time.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local player = Players.LocalPlayer
local FONT = Enum.Font.GothamBold

local DebriefController = {}

local function text(parent: Instance, value: string, height: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, height)
	l.Font = FONT
	l.TextScaled = true
	l.TextWrapped = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Text = value
	l.Parent = parent
	return l
end

local function show(payload: Types.DebriefPayload)
	local playerGui = player:WaitForChild("PlayerGui")
	local old = playerGui:FindFirstChild("Debrief")
	if old then
		old:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "Debrief"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.new(0.5, 0, 0.5, 0)
	panel.Size = UDim2.new(0.5, 0, 0.75, 0)
	panel.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
	panel.BackgroundTransparency = 0.05
	panel.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 16)
	c.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 16)
	pad.PaddingBottom = UDim.new(0, 16)
	pad.PaddingLeft = UDim.new(0, 20)
	pad.PaddingRight = UDim.new(0, 20)
	pad.Parent = panel

	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.Size = UDim2.new(1, 0, 1, -50)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ScrollBarThickness = 6
	scroll.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local stars = string.rep("★", payload.stars) .. string.rep("☆", 3 - payload.stars)
	text(scroll, stars, 60, Color3.fromRGB(255, 205, 60))

	local headline = if payload.escaped
		then `You escaped in {payload.escapeSeconds or 0}s!`
		else "The firefighters rescued you this time."
	text(scroll, headline, 32)
	text(scroll, `+{payload.xpEarned} XP  •  Rank: {payload.rank}`, 24, Color3.fromRGB(150, 200, 255))

	if #payload.good > 0 then
		text(scroll, "👍 Great job", 28, Color3.fromRGB(110, 220, 140))
		for _, line in payload.good do
			local suffix = if line.count > 1 then ` x{line.count}` else ""
			text(scroll, `• {line.title}{suffix}`, 22)
		end
	end
	if #payload.mistakes > 0 then
		text(scroll, "💡 Next time", 28, Color3.fromRGB(255, 170, 80))
		for _, line in payload.mistakes do
			text(scroll, `• {line.tip}`, 22)
		end
	end

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(0.5, 1)
	close.Position = UDim2.new(0.5, 0, 1, 0)
	close.Size = UDim2.new(0.4, 0, 0, 42)
	close.BackgroundColor3 = Color3.fromRGB(220, 60, 50)
	close.Font = FONT
	close.TextScaled = true
	close.TextColor3 = Color3.new(1, 1, 1)
	close.Text = "Continue"
	close.Parent = panel
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 10)
	cc.Parent = close
	close.Activated:Connect(function()
		gui:Destroy()
	end)

	if Config.Sounds.StarEarned ~= "" and payload.stars > 0 then
		local s = Instance.new("Sound")
		s.SoundId = Config.Sounds.StarEarned
		s.Parent = gui
		s:Play()
	end

	task.delay(Config.DebriefSeconds + 3, function()
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

function DebriefController.Start()
	Remotes.Debrief.OnClientEvent:Connect(show)
end

return DebriefController
