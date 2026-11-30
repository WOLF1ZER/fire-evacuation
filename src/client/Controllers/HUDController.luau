--!strict
-- Wave banner, coin/income/backpack pills, theme pill, smoke bar, caught overlay,
-- big notices and tip toasts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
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
		return `✅ Safe for now! Rescue pets 🐾   Next wave in {remaining()}s`, UI.Good
	elseif state.phase == "Warning" and wave then
		return `{wave.icon} {string.upper(wave.name)} IN {remaining()}!  {wave.warning}`, UI.Danger
	elseif state.phase == "Wave" and wave then
		local action = if wave.element == "Smoke" then "CROUCH (C)!" else "SHELTER + CLOSE THE DOOR!"
		return `{wave.icon} {wave.name} is passing: {action}`, UI.Danger
	elseif state.phase == "Rebuild" then
		return "🏗️ The building is changing...", UI.Bad
	end
	return "", UI.Dark
end

-- A rounded pill with a gradient: returns the frame and its label.
local function pill(parent: Instance, width: number, color: Color3, order: number): (Frame, TextLabel)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(width, 38)
	f.BackgroundColor3 = UI.White
	f.LayoutOrder = order
	f.Parent = parent
	UI.Round(f)
	UI.Gradient(f, UI.Lighten(UI.Dark, 0.12), UI.Darker)
	UI.Stroke(f, color, 2.5, 0.1)
	local label = UI.Label(f, "", UDim2.new(1, -16, 1, -8), color, 26)
	label.Position = UDim2.fromOffset(8, 4)
	return f, label
end

function HUDController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Wave banner ---------------------------------------------------------------------------
	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 8)
	banner.Size = UDim2.new(0.6, 0, 0, 48)
	banner.BackgroundColor3 = UI.White
	banner.Parent = gui
	UI.Corner(banner, 16)
	local bannerGradient = UI.Gradient(banner, UI.Good, UI.Good)
	local bannerStroke = UI.Stroke(banner, UI.White, 3, 0.3)
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(760, 48)
	sizeLimit.Parent = banner
	UI.Padding(banner, 6)
	local bannerLabel = UI.Label(banner, "", UDim2.fromScale(1, 1), UI.White, 30)
	bannerLabel.TextStrokeTransparency = 0.35
	local bannerScale = UI.Scale(banner)

	-- Coins / income / backpack pills ---------------------------------------------------------
	local stats = Instance.new("Frame")
	stats.BackgroundTransparency = 1
	stats.AnchorPoint = Vector2.new(0.5, 0)
	stats.Position = UDim2.new(0.5, 0, 0, 62)
	stats.Size = UDim2.fromOffset(420, 38)
	stats.Parent = gui
	local statsLayout = Instance.new("UIListLayout")
	statsLayout.FillDirection = Enum.FillDirection.Horizontal
	statsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	statsLayout.Padding = UDim.new(0, 8)
	statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	statsLayout.Parent = stats
	local coinsPill, coinsLabel = pill(stats, 150, UI.Gold, 1)
	local _, incomeLabel = pill(stats, 110, Color3.fromRGB(140, 235, 150), 2)
	local carryPill, carryLabel = pill(stats, 110, UI.White, 3)

	-- Which building we are in
	local themePill = Instance.new("TextLabel")
	themePill.AnchorPoint = Vector2.new(0.5, 0)
	themePill.Position = UDim2.new(0.5, 0, 0, 106)
	themePill.Size = UDim2.fromOffset(220, 24)
	themePill.BackgroundColor3 = UI.Darker
	themePill.BackgroundTransparency = 0.35
	themePill.Font = UI.Font
	themePill.TextScaled = true
	themePill.TextColor3 = UI.Muted
	themePill.Parent = gui
	UI.Round(themePill)
	local function refreshTheme()
		local name = workspace:GetAttribute("ThemeName")
		themePill.Text = if typeof(name) == "string" then name else ""
		themePill.Visible = themePill.Text ~= ""
	end
	workspace:GetAttributeChangedSignal("ThemeName"):Connect(refreshTheme)
	refreshTheme()

	local lastCoins = (player:GetAttribute("Coins") :: number?) or 0
	local function refreshStats()
		local coins = (player:GetAttribute("Coins") :: number?) or 0
		local income = (player:GetAttribute("Income") :: number?) or 0
		coinsLabel.Text = `💰 {UI.Short(coins)}`
		incomeLabel.Text = `⚡ +{UI.Short(income)}/s`
		local carrying = (player:GetAttribute("Carrying") :: number?) or 0
		local max = (player:GetAttribute("CarryMax") :: number?) or 1
		carryLabel.Text = `🎒 {carrying}/{max}`
		carryLabel.TextColor3 = if carrying >= max then UI.Gold else UI.White
		-- Pop the coin pill for real rewards (not the every-second income tick).
		if coins - lastCoins > income + 1 then
			UI.Pop(coinsPill, 1.25)
		end
		lastCoins = coins
	end
	for _, attr in { "Coins", "Income", "Carrying", "CarryMax" } do
		player:GetAttributeChangedSignal(attr):Connect(refreshStats)
	end
	player:GetAttributeChangedSignal("Carrying"):Connect(function()
		UI.Pop(carryPill, 1.2)
	end)
	refreshStats()

	-- Smoke exposure bar (above the hotbar) --------------------------------------------------
	local barBack = UI.Panel(gui, "ExposureBar")
	barBack.AnchorPoint = Vector2.new(0.5, 1)
	barBack.Position = UDim2.new(0.5, 0, 1, -128)
	barBack.Size = UDim2.new(0.3, 0, 0, 28)
	barBack.Visible = false
	UI.Padding(barBack, 4)
	local _, barFill = UI.Bar(barBack, UDim2.fromScale(1, 1), UI.Good)
	local barText = UI.Label(barBack, "💨 SMOKE", UDim2.fromScale(1, 1), UI.White, 20)
	barText.ZIndex = 3
	local barGradient = barFill:FindFirstChildOfClass("UIGradient") :: UIGradient
	player:GetAttributeChangedSignal("Exposure"):Connect(function()
		local exposure = (player:GetAttribute("Exposure") :: number?) or 0
		local alpha = math.clamp(exposure / 100, 0, 1)
		barBack.Visible = exposure > 1
		barFill.Size = UDim2.fromScale(alpha, 1)
		local color = UI.Good:Lerp(UI.Danger, alpha)
		barGradient.Color = ColorSequence.new(UI.Lighten(color, 0.3), color)
		barText.Text = if alpha > 0.7 then "💨 TOO MUCH SMOKE! CROUCH!" else "💨 SMOKE"
	end)

	-- Caught overlay: the screen dims and an ambulance card pops in ---------------------------
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.Visible = false
	dim.ZIndex = 10
	dim.Parent = gui
	local caught = UI.Panel(dim, "Caught", UI.Danger)
	caught.AnchorPoint = Vector2.new(0.5, 0.5)
	caught.Position = UDim2.fromScale(0.5, 0.42)
	caught.Size = UDim2.new(0.5, 0, 0, 110)
	caught.ZIndex = 11
	UI.Padding(caught, 10)
	local caughtTitle = UI.Label(caught, "🚑 CAUGHT!", UDim2.fromScale(1, 0.5), UI.White, 44)
	caughtTitle.ZIndex = 12
	local caughtSub = UI.Label(
		caught,
		"The firefighters are carrying you out...",
		UDim2.fromScale(1, 0.45),
		UI.Lighten(UI.Danger, 0.7),
		26
	)
	caughtSub.Position = UDim2.fromScale(0, 0.55)
	caughtSub.ZIndex = 12
	player:GetAttributeChangedSignal("KnockedOut"):Connect(function()
		if player:GetAttribute("KnockedOut") == true then
			dim.Visible = true
			UI.Tween(dim, 0.4, { BackgroundTransparency = 0.45 })
			UI.Pop(caught, 0.5)
		else
			UI.Tween(dim, 0.5, { BackgroundTransparency = 1 }).Completed:Connect(function()
				if player:GetAttribute("KnockedOut") ~= true then
					dim.Visible = false
				end
			end)
		end
	end)

	-- Big notices (new pet, new safety card, new building) -----------------------------------
	local notice = UI.Label(gui, "", UDim2.new(0.75, 0, 0, 64), UI.Gold, 48)
	notice.AnchorPoint = Vector2.new(0.5, 0.5)
	notice.Position = UDim2.fromScale(0.5, 0.42)
	notice.TextStrokeTransparency = 0
	notice.TextStrokeColor3 = Color3.fromRGB(90, 40, 0)
	notice.Visible = false
	local noticeToken = 0
	Remotes.Notice.OnClientEvent:Connect(function(text: string)
		noticeToken += 1
		local mine = noticeToken
		notice.Text = text
		notice.TextTransparency = 0
		notice.TextStrokeTransparency = 0
		notice.Visible = true
		UI.Pop(notice, 0.4)
		UI.PlaySound(Config.Sounds.Reward, 0.5)
		task.delay(3.5, function()
			if mine == noticeToken then
				UI.Tween(notice, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
			end
		end)
	end)

	-- Tip toasts: top centre under the stats (the right side belongs to the minimap).
	-- Newest on top, at most 3 at a time.
	local toasts = Instance.new("Frame")
	toasts.BackgroundTransparency = 1
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.Position = UDim2.new(0.5, 0, 0, 138)
	toasts.Size = UDim2.fromOffset(440, 180)
	toasts.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = toasts
	local toastCount = 0
	local live: { Frame } = {}
	Remotes.SafetyTip.OnClientEvent:Connect(function(text: string, positive: boolean)
		toastCount += 1
		local toast = UI.Panel(toasts, "Toast", if positive then UI.Good else UI.Bad)
		toast.Size = UDim2.new(1, 0, 0, 48)
		toast.LayoutOrder = -toastCount
		UI.Padding(toast, 7)
		local label = UI.Label(toast, text, UDim2.fromScale(1, 1), UI.White, 22)
		label.TextStrokeTransparency = 0.5
		UI.Pop(toast, 0.7)
		table.insert(live, toast)
		if #live > 3 then
			local oldest = table.remove(live, 1)
			if oldest then
				oldest:Destroy()
			end
		end
		task.delay(4.5, function()
			if toast.Parent then
				UI.Tween(UI.Scale(toast), 0.25, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.wait(0.25)
				local i = table.find(live, toast)
				if i then
					table.remove(live, i)
				end
				toast:Destroy()
			end
		end)
	end)

	Remotes.WaveState.OnClientEvent:Connect(function(newState: Types.WaveState)
		local changed = newState.phase ~= state.phase
		state = newState
		if changed then
			UI.Pop(banner, 0.85)
		end
	end)

	-- Banner text + colour, pulsing while danger is near.
	local t = 0
	while true do
		local dt = task.wait(0.1)
		t += dt
		local text, color = bannerText()
		bannerLabel.Text = text
		bannerGradient.Color = ColorSequence.new(UI.Lighten(color, 0.2), UI.Darken(color, 0.15))
		local danger = state.phase == "Warning" or state.phase == "Wave"
		bannerStroke.Color = if danger then UI.Gold else UI.White
		bannerScale.Scale = if danger then 1 + 0.03 * math.sin(t * 8) else bannerScale.Scale
	end
end

return HUDController
