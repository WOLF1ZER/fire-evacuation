--!strict
-- Wave banner, coin/income/backpack pills, theme pill, smoke bar, caught overlay,
-- big notices and tip toasts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local WaveTypes = require(ReplicatedStorage.Shared.WaveTypes)
local Sounds = require(script.Parent.Parent.Sounds)
local UI = require(script.Parent.Parent.UI)

local player = Players.LocalPlayer

-- Must match MinimapController (map in the top-left corner).
local MAP_LEFT, MAP_SIZE = 12, 190
local RIGHT_WIDTH = 240 -- right column (HP + stats)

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
	elseif state.phase == "Rebuild" and state.endsAt and remaining() > 0 then
		return `🎉 All pets rescued! New building in {remaining()}s`, UI.Gold
	elseif state.phase == "Rebuild" then
		return "🏗️ The building is changing...", UI.Bad
	end
	return "", UI.Dark
end

local CHIP_BG = Color3.fromRGB(18, 20, 30)

-- A small round icon on a dark background with a coloured ring (emoji stay readable).
local function iconBubble(parent: Instance, icon: string, accent: Color3, px: number): Frame
	local bubble = Instance.new("Frame")
	bubble.Size = UDim2.fromOffset(px, px)
	bubble.BackgroundColor3 = UI.Lighten(CHIP_BG, 0.08)
	bubble.Parent = parent
	UI.Round(bubble)
	UI.Stroke(bubble, accent, 2)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.Size = UDim2.fromScale(0.7, 0.7)
	l.TextScaled = true
	l.Text = icon
	l.Parent = bubble
	return bubble
end

-- A compact stat chip: dark capsule, round icon, crisp fixed-size value text.
-- Only as wide as its content.
local function chip(parent: Instance, icon: string, accent: Color3, order: number): (Frame, TextLabel)
	local f = Instance.new("Frame")
	f.AutomaticSize = Enum.AutomaticSize.X
	f.Size = UDim2.fromOffset(0, 30)
	f.BackgroundColor3 = CHIP_BG
	f.BackgroundTransparency = 0.2
	f.LayoutOrder = order
	f.Parent = parent
	UI.Round(f)
	UI.Stroke(f, UI.White, 1.5, 0.8)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = f
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 3)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = f
	iconBubble(f, icon, accent, 24).LayoutOrder = 1
	local value = Instance.new("TextLabel")
	value.AutomaticSize = Enum.AutomaticSize.X
	value.Size = UDim2.new(0, 0, 1, 0)
	value.BackgroundTransparency = 1
	value.Font = UI.Font
	value.TextSize = 18
	value.TextColor3 = UI.White
	value.TextStrokeTransparency = 0.7
	value.LayoutOrder = 2
	value.Parent = f
	return f, value
end

function HUDController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Top column: sits to the RIGHT of the minimap (top-left) and fills the space up to
	-- the screen edge, so nothing overlaps on small screens. Stacked: banner, stats,
	-- HP, building name, tips. Scales down with the screen like the minimap does.
	local top = Instance.new("Frame")
	top.Name = "TopColumn"
	top.BackgroundTransparency = 1
	top.Parent = gui
	local topLayout = Instance.new("UIListLayout")
	topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	topLayout.Padding = UDim.new(0, 8)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = top
	local topScale = Instance.new("UIScale")
	topScale.Parent = top
	-- Right column, top-aligned with the map: HP, coins, income, backpack, building name.
	local right = Instance.new("Frame")
	right.Name = "RightColumn"
	right.BackgroundTransparency = 1
	right.AnchorPoint = Vector2.new(1, 0)
	right.Size = UDim2.fromOffset(RIGHT_WIDTH, 260)
	right.Parent = gui
	local rightLayout = Instance.new("UIListLayout")
	rightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rightLayout.Padding = UDim.new(0, 8)
	rightLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rightLayout.Parent = right
	local rightScale = Instance.new("UIScale")
	rightScale.Parent = right
	-- Roblox's player list sits in the top-right corner too; our HUD already shows coins.
	task.spawn(function()
		for _ = 1, 10 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false) then
				break
			end
			task.wait(0.5)
		end
	end)

	-- The middle column (banner + tips) fills the space between the map and the right column.
	local function placeTop()
		local camera = workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 800)
		local s = math.clamp(viewport.Y / 820, 0.6, 1)
		local left = MAP_LEFT + MAP_SIZE * s + 14
		local rightEdge = viewport.X - 12 - RIGHT_WIDTH * s - 14
		topScale.Scale = s
		top.Position = UDim2.fromOffset(left, 6)
		top.Size = UDim2.fromOffset(math.max(rightEdge - left, 160) / s, 420)
		rightScale.Scale = s
		right.Position = UDim2.new(1, -12, 0, 6)
	end
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeTop)
	end
	placeTop()

	-- Build version in the bottom-left corner (testers can report it)
	local versionTag = Instance.new("TextLabel")
	versionTag.BackgroundTransparency = 1
	versionTag.AnchorPoint = Vector2.new(0, 1)
	versionTag.Position = UDim2.new(0, 8, 1, -4)
	versionTag.Size = UDim2.fromOffset(120, 14)
	versionTag.Font = UI.Font
	versionTag.TextSize = 12
	versionTag.TextColor3 = Color3.new(1, 1, 1)
	versionTag.TextTransparency = 0.5
	versionTag.TextXAlignment = Enum.TextXAlignment.Left
	versionTag.Text = `v{Config.Version}`
	versionTag.Parent = gui

	-- Wave banner ---------------------------------------------------------------------------
	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.Size = UDim2.new(1, 0, 0, 44)
	banner.LayoutOrder = 1
	banner.BackgroundColor3 = UI.White
	banner.Parent = top
	UI.Corner(banner, 16)
	local bannerGradient = UI.Gradient(banner, UI.Good, UI.Good)
	local bannerStroke = UI.Stroke(banner, UI.White, 3, 0.3)
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(760, 44)
	sizeLimit.Parent = banner
	UI.Padding(banner, 6)
	local bannerLabel = UI.Label(banner, "", UDim2.fromScale(1, 1), UI.White, 30)
	bannerLabel.TextStrokeTransparency = 0.35
	local bannerScale = UI.Scale(banner)

	-- Coins / income / backpack chips ----------------------------------------------------------
	local stats = Instance.new("Frame")
	stats.BackgroundTransparency = 1
	stats.Size = UDim2.new(1, 0, 0, 3 * 30 + 2 * 6)
	stats.LayoutOrder = 2
	stats.Parent = right
	local statsLayout = Instance.new("UIListLayout")
	statsLayout.FillDirection = Enum.FillDirection.Vertical
	statsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	statsLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	statsLayout.Padding = UDim.new(0, 6)
	statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	statsLayout.Parent = stats
	local coinsPill, coinsLabel = chip(stats, "💰", UI.Gold, 1)
	local _, incomeLabel = chip(stats, "⚡", Color3.fromRGB(120, 230, 140), 2)
	local carryPill, carryLabel = chip(stats, "🎒", Color3.fromRGB(255, 120, 120), 3)

	-- Building card: icon + building name, and a progress bar of rescued pets.
	local buildingCard = Instance.new("Frame")
	buildingCard.Size = UDim2.fromOffset(230, 52)
	buildingCard.LayoutOrder = 3
	buildingCard.BackgroundColor3 = CHIP_BG
	buildingCard.BackgroundTransparency = 0.2
	buildingCard.Visible = false
	buildingCard.Parent = right
	UI.Corner(buildingCard, 14)
	UI.Stroke(buildingCard, UI.White, 1.5, 0.8)
	local buildingIcon = iconBubble(buildingCard, "🏢", Color3.fromRGB(120, 170, 255), 30)
	buildingIcon.Position = UDim2.fromOffset(6, 5)
	local buildingIconLabel = buildingIcon:FindFirstChildOfClass("TextLabel") :: TextLabel
	local buildingName = Instance.new("TextLabel")
	buildingName.BackgroundTransparency = 1
	buildingName.Position = UDim2.fromOffset(42, 4)
	buildingName.Size = UDim2.new(1, -48, 0, 22)
	buildingName.Font = UI.Font
	buildingName.TextSize = 17
	buildingName.TextColor3 = UI.White
	buildingName.TextStrokeTransparency = 0.7
	buildingName.TextXAlignment = Enum.TextXAlignment.Left
	buildingName.TextTruncate = Enum.TextTruncate.AtEnd
	buildingName.Parent = buildingCard
	-- Rescue progress: full-size rounded fill revealed with UI.MaskFill (stays inside the bar)
	local progress = Instance.new("Frame")
	progress.Position = UDim2.fromOffset(42, 28)
	progress.Size = UDim2.new(1, -50, 0, 16)
	progress.BackgroundColor3 = Color3.fromRGB(40, 44, 60)
	progress.Parent = buildingCard
	UI.Round(progress)
	local progressFill = Instance.new("Frame")
	progressFill.Size = UDim2.fromScale(1, 1)
	progressFill.BackgroundColor3 = UI.White
	progressFill.BorderSizePixel = 0
	progressFill.Parent = progress
	UI.Round(progressFill)
	local progressGradient = UI.Gradient(progressFill, Color3.fromRGB(120, 230, 150), Color3.fromRGB(40, 170, 90))
	local progressText = Instance.new("TextLabel")
	progressText.BackgroundTransparency = 1
	progressText.Size = UDim2.fromScale(1, 1)
	progressText.Font = UI.Font
	progressText.TextSize = 12
	progressText.TextColor3 = UI.White
	progressText.TextStrokeTransparency = 0.3
	progressText.ZIndex = 3
	progressText.Parent = progress

	local lastLeft: number? = nil
	local function refreshTheme()
		local name = workspace:GetAttribute("ThemeName")
		if typeof(name) ~= "string" then
			buildingCard.Visible = false
			return
		end
		buildingCard.Visible = true
		-- ThemeName is "<emoji> <name>": split it into the icon and the name.
		local icon, title = string.match(name, "^(%S+)%s+(.+)$")
		buildingIconLabel.Text = icon or "🏢"
		buildingName.Text = title or name
		local left = workspace:GetAttribute("PetsLeft")
		local total = workspace:GetAttribute("PetsTotal")
		if typeof(left) == "number" and typeof(total) == "number" and total > 0 then
			local rescued = total - left
			progress.Visible = true
			local color = if left == 0 then UI.Gold else Color3.fromRGB(60, 190, 110)
			progressGradient.Color = ColorSequence.new(UI.Lighten(color, 0.35), color)
			UI.MaskFill(progressGradient, rescued / total)
			progressText.Text = if left == 0 then "All rescued! 🎉" else `🐾 {rescued} / {total} rescued`
			if lastLeft and left < lastLeft then
				UI.Pop(buildingCard, 1.05)
			end
			lastLeft = left
		else
			progress.Visible = false
		end
	end
	for _, attr in { "ThemeName", "PetsLeft", "PetsTotal" } do
		workspace:GetAttributeChangedSignal(attr):Connect(refreshTheme)
	end
	refreshTheme()

	local lastCoins = (player:GetAttribute("Coins") :: number?) or 0
	local function refreshStats()
		local coins = (player:GetAttribute("Coins") :: number?) or 0
		local income = (player:GetAttribute("Income") :: number?) or 0
		coinsLabel.Text = UI.Short(coins)
		incomeLabel.Text = `+{UI.Short(income)}/s`
		local carrying = (player:GetAttribute("Carrying") :: number?) or 0
		local max = (player:GetAttribute("CarryMax") :: number?) or 1
		carryLabel.Text = `{carrying}/{max}`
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

	-- HP bar (top column, under the coins) ------------------------------------------------
	-- Nobody really takes damage in this game: HP is 100 - smoke/heat exposure.
	-- Smoke (standing) and flames drain it, clean air refills it, at 0 you are caught.
	task.spawn(function()
		for _ = 1, 10 do -- Roblox's own health bar would only ever show full: hide it
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false) then
				break
			end
			task.wait(0.5)
		end
	end)
	-- Compact: heart bubble + slim bar (~230 px), the number sits inside the bar.
	local hpRow = Instance.new("Frame")
	hpRow.BackgroundTransparency = 1
	hpRow.Size = UDim2.fromOffset(230, 26)
	hpRow.LayoutOrder = 1
	hpRow.Parent = right
	local heart = iconBubble(hpRow, "❤️", Color3.fromRGB(255, 90, 110), 26)
	heart.ZIndex = 4
	local heartScale = UI.Scale(heart)
	local hp = Instance.new("Frame")
	hp.Name = "HPBar"
	hp.AnchorPoint = Vector2.new(0, 0.5)
	hp.Position = UDim2.new(0, 32, 0.5, 0)
	hp.Size = UDim2.new(1, -32, 0, 18)
	hp.BackgroundColor3 = CHIP_BG
	hp.BackgroundTransparency = 0.2
	hp.Parent = hpRow
	UI.Round(hp)
	local hpStroke = UI.Stroke(hp, UI.White, 1.5, 0.7)
	local hpScale = UI.Scale(hpRow)
	local trail = Instance.new("Frame") -- white "damage trail" that catches up slowly
	trail.Position = UDim2.fromOffset(2, 2)
	trail.Size = UDim2.new(1, -4, 1, -4)
	trail.BackgroundColor3 = Color3.fromRGB(255, 245, 235)
	trail.BorderSizePixel = 0
	trail.Parent = hp
	UI.Round(trail)
	local fill = Instance.new("Frame")
	fill.Position = UDim2.fromOffset(2, 2)
	fill.Size = UDim2.new(1, -4, 1, -4)
	fill.BackgroundColor3 = UI.White
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	fill.Parent = hp
	UI.Round(fill)
	local fillGradient = UI.Gradient(fill, UI.Lighten(UI.Good, 0.3), UI.Good)
	local hpText = Instance.new("TextLabel")
	hpText.BackgroundTransparency = 1
	hpText.Size = UDim2.fromScale(1, 1)
	hpText.Font = UI.Font
	hpText.TextSize = 13
	hpText.TextColor3 = UI.White
	hpText.TextStrokeTransparency = 0.4
	hpText.Text = "100"
	hpText.ZIndex = 3
	hpText.Parent = hp

	-- Fill and trail keep the bar's rounded shape; UI.MaskFill hides the empty part
	-- (shrinking a rounded frame pokes out of the border at low HP).
	local trailGradient = UI.Gradient(trail, UI.White, UI.White)
	local fillShown, fillTarget, trailShown = 1, 1, 1
	local trailHoldUntil = 0
	RunService.RenderStepped:Connect(function(dt: number)
		if math.abs(fillShown - fillTarget) > 0.001 then
			fillShown += (fillTarget - fillShown) * math.min(1, dt * 14)
			UI.MaskFill(fillGradient, fillShown)
		end
		-- The white trail waits a moment after damage, then slides down (never below the fill)
		local trailTarget = if os.clock() < trailHoldUntil then trailShown else fillShown
		trailTarget = math.max(trailTarget, fillShown)
		if math.abs(trailShown - trailTarget) > 0.001 then
			trailShown += (trailTarget - trailShown) * math.min(1, dt * 5)
			UI.MaskFill(trailGradient, trailShown)
		end
	end)
	UI.MaskFill(fillGradient, 1)
	UI.MaskFill(trailGradient, 1)

	local lastHp = 100
	local function refreshHp()
		local exposure = (player:GetAttribute("Exposure") :: number?) or 0
		local knocked = player:GetAttribute("KnockedOut") == true
		local value = if knocked then 0 else math.clamp(100 - exposure, 0, 100)
		local alpha = value / 100
		fillTarget = alpha
		local color = if alpha > 0.6 then UI.Good elseif alpha > 0.3 then UI.Bad else UI.Danger
		fillGradient.Color = ColorSequence.new(UI.Lighten(color, 0.35), color)
		if value < lastHp - 0.5 then
			-- Took damage: the trail waits a moment, then slides down; the bar shakes.
			trailHoldUntil = os.clock() + 0.35
			hpStroke.Color = UI.Danger
			hpStroke.Transparency = 0.1
			UI.Pop(hpRow, 1.06)
		else
			hpStroke.Color = UI.White
			hpStroke.Transparency = 0.7
		end
		local healing = value >= lastHp
		lastHp = value
		local hint = if knocked
			then "🚑 Caught!"
			elseif
				player:GetAttribute("InSmoke") == true and player:GetAttribute("Crouching") ~= true
			then "💨 Crouch!"
			elseif player:GetAttribute("InSmoke") == true then "💨 Stay low"
			elseif value < 100 and healing then "Breathing… ❤️‍🩹"
			elseif value < 100 then "🔥 Too hot!"
			else ""
		hpText.Text = if hint ~= "" then `{math.floor(value + 0.5)}  •  {hint}` else `{math.floor(value + 0.5)} / 100`
	end
	for _, attr in { "Exposure", "KnockedOut", "InSmoke", "Crouching" } do
		player:GetAttributeChangedSignal(attr):Connect(refreshHp)
	end
	refreshHp()
	-- Low HP: the heart beats and the bar pulses.
	task.spawn(function()
		while true do
			local dt = task.wait(0.05)
			local beat = lastHp < 30 and lastHp > 0
			local t = os.clock()
			heartScale.Scale = if beat then 1 + 0.15 * math.abs(math.sin(t * 6)) else 1
			if beat then
				hpScale.Scale = 1 + 0.02 * math.sin(t * 12)
			elseif math.abs(hpScale.Scale - 1) > 0.001 and dt > 0 then
				hpScale.Scale += (1 - hpScale.Scale) * 0.3
			end
		end
	end)

	-- Caught: an ambulance card pops in (no screen dimming) -----------------------------------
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
			UI.Pop(caught, 0.5)
		else
			dim.Visible = false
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
		Sounds.Play("Notice")
		task.delay(3.5, function()
			if mine == noticeToken then
				UI.Tween(notice, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
			end
		end)
	end)

	-- Tip toasts: in the top column, under the building name.
	-- Newest on top, at most 3 at a time.
	local toasts = Instance.new("Frame")
	toasts.BackgroundTransparency = 1
	toasts.Size = UDim2.new(1, 0, 0, 170)
	toasts.LayoutOrder = 2
	toasts.Parent = top
	local toastCap = Instance.new("UISizeConstraint")
	toastCap.MaxSize = Vector2.new(440, 170)
	toastCap.Parent = toasts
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
		toast.Size = UDim2.new(1, 0, 0, 44)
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
