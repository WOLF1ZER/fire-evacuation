--!strict
-- Wave banner, coins/carrying, smoke bar, caught overlay, notices and tip toasts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local WaveTypes = require(ReplicatedStorage.Shared.WaveTypes)
local UI = require(script.Parent.Parent.UI)

local player = Players.LocalPlayer

local HUDController = {}

local state: Types.WaveState = { phase = "Calm", waveNumber = 0 }

local function remaining(): number
	return if state.endsAt then math.max(0, math.ceil(state.endsAt - workspace:GetServerTimeNow())) else 0
end

local function bannerText(): (string, Color3)
	local wave = if state.waveId then WaveTypes[state.waveId] else nil
	if state.phase == "Calm" then
		return `✅ Safe for now! Rescue pets 🐾  Next wave in {remaining()}s`, UI.Good
	elseif state.phase == "Warning" and wave then
		return `{wave.icon} {string.upper(wave.name)} IN {remaining()}! {wave.warning}`, UI.Danger
	elseif state.phase == "Wave" and wave then
		local action = if wave.element == "Smoke" then "CROUCH (C)!" else "SHELTER + CLOSE THE DOOR!"
		return `{wave.icon} {wave.name} is passing: {action}`, UI.Danger
	elseif state.phase == "Rebuild" then
		return "🏗️ The building is changing...", UI.Bad
	end
	return "", UI.Dark
end

function HUDController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HUD"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Wave banner
	local banner = UI.Panel(gui, "Banner")
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 8)
	banner.Size = UDim2.new(0.62, 0, 0, 46)
	UI.Padding(banner, 6)
	local bannerLabel = UI.Label(banner, "", UDim2.fromScale(1, 1))

	-- Coins / income / carrying
	local stats = UI.Panel(gui, "Stats")
	stats.Position = UDim2.new(0, 12, 0.5, -150)
	stats.Size = UDim2.new(0, 190, 0, 96)
	UI.Padding(stats, 8)
	local coinsLabel = UI.Label(stats, "💰 0", UDim2.new(1, 0, 0.42, 0), UI.Gold)
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
	local incomeLabel = UI.Label(stats, "+0/s", UDim2.new(1, 0, 0.24, 0), Color3.fromRGB(160, 230, 160))
	incomeLabel.Position = UDim2.fromScale(0, 0.42)
	incomeLabel.TextXAlignment = Enum.TextXAlignment.Left
	local carryLabel = UI.Label(stats, "🎒 0/1", UDim2.new(1, 0, 0.34, 0))
	carryLabel.Position = UDim2.fromScale(0, 0.66)
	carryLabel.TextXAlignment = Enum.TextXAlignment.Left

	local function refreshStats()
		coinsLabel.Text = `💰 {UI.Short((player:GetAttribute("Coins") :: number?) or 0)}`
		incomeLabel.Text = `+{UI.Short((player:GetAttribute("Income") :: number?) or 0)}/s`
		local carrying = (player:GetAttribute("Carrying") :: number?) or 0
		local max = (player:GetAttribute("CarryMax") :: number?) or 1
		carryLabel.Text = `🎒 {carrying}/{max}`
		carryLabel.TextColor3 = if carrying >= max then UI.Gold else Color3.new(1, 1, 1)
	end
	for _, attr in { "Coins", "Income", "Carrying", "CarryMax" } do
		player:GetAttributeChangedSignal(attr):Connect(refreshStats)
	end
	refreshStats()

	-- Smoke exposure bar
	local barBack = UI.Panel(gui, "ExposureBar")
	barBack.AnchorPoint = Vector2.new(0.5, 1)
	barBack.Position = UDim2.new(0.5, 0, 1, -100)
	barBack.Size = UDim2.new(0.3, 0, 0, 20)
	barBack.Visible = false
	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = UI.Good
	barFill.Parent = barBack
	UI.Corner(barFill)
	local barText = UI.Label(barBack, "💨 Smoke", UDim2.fromScale(1, 1))
	barText.ZIndex = 2
	player:GetAttributeChangedSignal("Exposure"):Connect(function()
		local exposure = (player:GetAttribute("Exposure") :: number?) or 0
		local alpha = math.clamp(exposure / 100, 0, 1)
		barBack.Visible = exposure > 1
		barFill.Size = UDim2.fromScale(alpha, 1)
		barFill.BackgroundColor3 = UI.Good:Lerp(UI.Danger, alpha)
	end)

	-- Caught overlay
	local caught = UI.Panel(gui, "Caught")
	caught.AnchorPoint = Vector2.new(0.5, 0.5)
	caught.Position = UDim2.fromScale(0.5, 0.4)
	caught.Size = UDim2.new(0.5, 0, 0, 70)
	caught.BackgroundColor3 = UI.Danger
	caught.Visible = false
	UI.Padding(caught, 8)
	UI.Label(caught, "🚑 Caught! The firefighters are carrying you out...", UDim2.fromScale(1, 1))
	player:GetAttributeChangedSignal("KnockedOut"):Connect(function()
		caught.Visible = player:GetAttribute("KnockedOut") == true
	end)

	-- Big notices (new pet, new safety card, maze rebuild)
	local notice = UI.Label(gui, "", UDim2.new(0.7, 0, 0, 56), UI.Gold)
	notice.AnchorPoint = Vector2.new(0.5, 0.5)
	notice.Position = UDim2.fromScale(0.5, 0.25)
	notice.TextStrokeTransparency = 0
	notice.Visible = false
	local noticeToken = 0
	Remotes.Notice.OnClientEvent:Connect(function(text: string)
		noticeToken += 1
		local mine = noticeToken
		notice.Text = text
		notice.TextTransparency = 0
		notice.TextStrokeTransparency = 0
		notice.Visible = true
		task.delay(3.5, function()
			if mine == noticeToken then
				TweenService:Create(notice, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end
		end)
	end)

	-- Tip toasts
	local toasts = Instance.new("Frame")
	toasts.BackgroundTransparency = 1
	toasts.AnchorPoint = Vector2.new(1, 1)
	toasts.Position = UDim2.new(1, -12, 1, -150)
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
		local toast = UI.Panel(toasts, "Toast")
		toast.LayoutOrder = toastCount
		toast.Size = UDim2.new(1, 0, 0, 50)
		toast.BackgroundColor3 = if positive then UI.Good else UI.Bad
		toast.BackgroundTransparency = 0.1
		UI.Padding(toast, 6)
		local label = UI.Label(toast, text, UDim2.fromScale(1, 1))
		task.delay(4.5, function()
			TweenService:Create(toast, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.4)
			toast:Destroy()
		end)
	end)

	Remotes.WaveState.OnClientEvent:Connect(function(newState: Types.WaveState)
		state = newState
	end)

	while true do
		local text, color = bannerText()
		bannerLabel.Text = text
		banner.BackgroundColor3 = color
		task.wait(0.2)
	end
end

return HUDController
