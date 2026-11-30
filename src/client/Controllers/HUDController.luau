--!strict
-- Top bar (phase + timer), smoke exposure bar, status messages and tip toasts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local player = Players.LocalPlayer

local HUDController = {}

local FONT = Enum.Font.GothamBold
local GOOD_COLOR = Color3.fromRGB(46, 160, 90)
local BAD_COLOR = Color3.fromRGB(220, 110, 30)

local currentInfo: Types.PhaseInfo = { phase = "Intermission" }

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent: Instance, name: string): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	l.BackgroundTransparency = 0.25
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Font = FONT
	l.TextScaled = true
	l.Parent = parent
	corner(l, 12)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = l
	return l
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function phaseText(info: Types.PhaseInfo): string
	local remaining = if info.endsAt then info.endsAt - workspace:GetServerTimeNow() else 0
	local number = (player:GetAttribute("EmergencyNumber") :: string?) or "112"
	local phase = info.phase
	if phase == "Intermission" then
		return `Next shift starts in {math.max(0, math.ceil(remaining))}s`
	elseif phase == "Briefing" then
		return `📋 {info.mapName or "Office"}: in a real fire, GET OUT, STAY OUT and call {number}!`
	elseif phase == "NormalWork" then
		return "🏢 Work time! Look around and find your exits."
	elseif phase == "Evacuation" then
		return `🚨 FIRE! Get to the assembly point! {formatTime(remaining)}`
	end
	return "Round over!"
end

function HUDController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HUD"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Phase bar
	local phaseLabel = label(gui, "Phase")
	phaseLabel.AnchorPoint = Vector2.new(0.5, 0)
	phaseLabel.Position = UDim2.new(0.5, 0, 0, 8)
	phaseLabel.Size = UDim2.new(0.6, 0, 0, 44)

	-- Status (knocked out / escaped)
	local status = label(gui, "Status")
	status.AnchorPoint = Vector2.new(0.5, 0.5)
	status.Position = UDim2.new(0.5, 0, 0.35, 0)
	status.Size = UDim2.new(0.5, 0, 0, 56)
	status.Visible = false

	-- Smoke exposure bar
	local barBack = Instance.new("Frame")
	barBack.Name = "ExposureBar"
	barBack.AnchorPoint = Vector2.new(0.5, 1)
	barBack.Position = UDim2.new(0.5, 0, 1, -90)
	barBack.Size = UDim2.new(0.3, 0, 0, 18)
	barBack.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	barBack.BackgroundTransparency = 0.3
	barBack.Visible = false
	barBack.Parent = gui
	corner(barBack, 9)
	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.new(0, 0, 1, 0)
	barFill.BackgroundColor3 = GOOD_COLOR
	barFill.Parent = barBack
	corner(barFill, 9)
	local barText = Instance.new("TextLabel")
	barText.BackgroundTransparency = 1
	barText.Size = UDim2.new(1, 0, 1, 0)
	barText.Font = FONT
	barText.TextScaled = true
	barText.TextColor3 = Color3.new(1, 1, 1)
	barText.Text = "💨 Smoke"
	barText.ZIndex = 2
	barText.Parent = barBack

	-- Toasts
	local toasts = Instance.new("Frame")
	toasts.Name = "Toasts"
	toasts.BackgroundTransparency = 1
	toasts.AnchorPoint = Vector2.new(1, 1)
	toasts.Position = UDim2.new(1, -16, 1, -140)
	toasts.Size = UDim2.new(0.32, 0, 0.5, 0)
	toasts.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = toasts

	local toastCount = 0
	Remotes.SafetyTip.OnClientEvent:Connect(function(text: string, positive: boolean)
		toastCount += 1
		local toast = label(toasts, "Toast")
		toast.LayoutOrder = toastCount
		toast.Size = UDim2.new(1, 0, 0, 52)
		toast.BackgroundColor3 = if positive then GOOD_COLOR else BAD_COLOR
		toast.BackgroundTransparency = 0.1
		toast.Text = text
		task.delay(4.5, function()
			local fade = TweenInfo.new(0.4)
			TweenService:Create(toast, fade, { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
			task.wait(0.4)
			toast:Destroy()
		end)
	end)

	local function refreshStatus()
		if player:GetAttribute("KnockedOut") == true then
			status.Text = "😵 Too much smoke! Wait for a teammate to help you up."
			status.Visible = true
		elseif player:GetAttribute("Escaped") == true then
			status.Text = "✅ You're safe! Stay at the assembly point."
			status.Visible = true
		else
			status.Visible = false
		end
	end
	player:GetAttributeChangedSignal("KnockedOut"):Connect(refreshStatus)
	player:GetAttributeChangedSignal("Escaped"):Connect(refreshStatus)

	player:GetAttributeChangedSignal("Exposure"):Connect(function()
		local exposure = (player:GetAttribute("Exposure") :: number?) or 0
		barBack.Visible = exposure > 1
		local alpha = math.clamp(exposure / 100, 0, 1)
		barFill.Size = UDim2.new(alpha, 0, 1, 0)
		barFill.BackgroundColor3 = GOOD_COLOR:Lerp(Color3.fromRGB(210, 40, 40), alpha)
	end)

	Remotes.PhaseChanged.OnClientEvent:Connect(function(info: Types.PhaseInfo)
		currentInfo = info
		phaseLabel.Text = phaseText(info)
	end)

	-- Refresh the timer a few times per second.
	while true do
		phaseLabel.Text = phaseText(currentInfo)
		task.wait(0.2)
	end
end

return HUDController
