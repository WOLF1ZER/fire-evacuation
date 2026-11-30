--!strict
-- Three menus in one animated window: 🛒 Shop (upgrades), 🐾 Pets (index), 📘 Safety Cards.
-- Side buttons show a red "!" when there is something new to look at.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local PetModels = require(ReplicatedStorage.Shared.PetModels)
local Pets = require(ReplicatedStorage.Shared.Pets)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SafetyLessons = require(ReplicatedStorage.Shared.SafetyLessons)
local Types = require(ReplicatedStorage.Shared.Types)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)
local UI = require(script.Parent.Parent.UI)

local player = Players.LocalPlayer

type Tab = "Shop" | "Pets" | "Safety"
type TabInfo = { id: Tab, icon: string, label: string, color: Color3 }

local TABS: { TabInfo } = {
	{ id = "Shop", icon = "🛒", label = "Shop", color = Color3.fromRGB(60, 150, 235) },
	{ id = "Pets", icon = "🐾", label = "Pets", color = Color3.fromRGB(240, 140, 40) },
	{ id = "Safety", icon = "📘", label = "Safety", color = Color3.fromRGB(70, 175, 100) },
}

local MenuController = {}

local profile: Types.ProfileSnapshot = { upgrades = {}, pets = {}, lessons = {}, rescued = 0 }
local openTab: Tab? = nil
local seenPets, seenLessons = -1, -1 -- counts the player has already looked at

local panel: Frame
local header: Frame
local headerGradient: UIGradient
local title: TextLabel
local subtitle: TextLabel
local list: ScrollingFrame
local tabButtons: { [string]: TextButton } = {}
local spinning: { Model } = {} -- pet models turning slowly in the Pet Index
local badges: { [string]: TextLabel } = {}
type SideButton = { button: TextButton, icon: TextLabel, label: TextLabel, cross: Frame }
local sideButtons: { [string]: SideButton } = {}

local function countTrue(t: { [string]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function tabInfo(id: Tab): TabInfo
	for _, info in TABS do
		if info.id == id then
			return info
		end
	end
	return TABS[1]
end

local function clear()
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for _, child in list:GetChildren() do
		if child:IsA("UIGridLayout") or child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function useList(): UIListLayout
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 8)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.Parent = list
	return l
end

local function useGrid(cell: Vector2): UIGridLayout
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	g.CellPadding = UDim2.fromOffset(10, 10)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.HorizontalAlignment = Enum.HorizontalAlignment.Center
	g.Parent = list
	return g
end

local function card(height: number, accent: Color3, order: number): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -12, 0, height)
	f.BackgroundColor3 = UI.White
	f.LayoutOrder = order
	f.Parent = list
	UI.Corner(f, 14)
	UI.Gradient(f, UI.Lighten(UI.Card, 0.06), UI.Darken(UI.Card, 0.2))
	UI.Stroke(f, accent, 2, 0.35)
	return f
end

local function iconBubble(parent: Instance, emoji: string, color: Color3, size: number): Frame
	local bubble = Instance.new("Frame")
	bubble.Size = UDim2.fromOffset(size, size)
	bubble.BackgroundColor3 = UI.White
	bubble.Parent = parent
	UI.Round(bubble)
	UI.Gradient(bubble, UI.Lighten(color, 0.3), UI.Darken(color, 0.25))
	UI.Stroke(bubble, UI.Darken(color, 0.5), 2)
	local label = UI.Label(bubble, emoji, UDim2.fromScale(0.75, 0.75), UI.White, 60)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	return bubble
end

-- Shop -------------------------------------------------------------------------------------

local function drawShop()
	local coins = (player:GetAttribute("Coins") :: number?) or 0
	subtitle.Text = `💰 {UI.Short(coins)} coins`
	useList()
	for i, def in Upgrades.List do
		local level = profile.upgrades[def.id] or 0
		local maxed = level >= def.maxLevel
		local cost = if maxed then 0 else Upgrades.Cost(def.id, level)
		local canBuy = not maxed and coins >= cost
		local accent = if maxed then UI.Gold elseif canBuy then UI.Good else UI.Muted

		local c = card(96, accent, i)
		UI.Padding(c, 10)
		local bubble = iconBubble(c, def.icon, Color3.fromRGB(60, 150, 235), 74)
		bubble.Position = UDim2.fromOffset(0, 1)

		local name = UI.Label(c, def.name, UDim2.new(0.55, -84, 0, 30), UI.White, 28)
		name.Position = UDim2.fromOffset(86, 0)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local nextText = if maxed
			then `{def.describe(level)}  •  MAXED!`
			else `{def.describe(level)}  ➜  {def.describe(level + 1)}`
		local desc = UI.Label(c, nextText, UDim2.new(0.55, -84, 0, 22), Color3.fromRGB(190, 205, 235), 20)
		desc.Position = UDim2.fromOffset(86, 32)
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.Font = UI.BodyFont

		local barBack, fill = UI.Bar(c, UDim2.new(0.55, -84, 0, 10), accent)
		barBack.Position = UDim2.fromOffset(86, 62)
		fill.Size = UDim2.fromScale(level / def.maxLevel, 1)
		local lv = UI.Label(c, `Lv {level}/{def.maxLevel}`, UDim2.fromOffset(80, 16), UI.Muted, 14)
		lv.AnchorPoint = Vector2.new(0, 0.5)
		lv.Position = UDim2.new(0.55, 6, 0, 67)
		lv.TextXAlignment = Enum.TextXAlignment.Left

		local button = UI.Button(
			c,
			if maxed then "⭐ MAX" else `💰 {UI.Short(cost)}`,
			if maxed then UI.Gold elseif canBuy then UI.Good else Color3.fromRGB(90, 92, 110),
			UDim2.new(0.3, 0, 0, 56)
		)
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.fromScale(1, 0.5)
		button.Activated:Connect(function()
			if not maxed then
				Remotes.BuyUpgrade:FireServer(def.id)
			end
		end)
	end
end

-- Pets -------------------------------------------------------------------------------------

local function drawPets()
	table.clear(spinning)
	local owned = 0
	useGrid(Vector2.new(128, 150))
	for i, def in Pets.List do
		local count = profile.pets[def.id] or 0
		local has = count > 0
		if has then
			owned += 1
		end
		local color = Pets.RarityColors[def.rarity]
		local c = Instance.new("Frame")
		c.BackgroundColor3 = UI.White
		c.LayoutOrder = i
		c.Parent = list
		UI.Corner(c, 16)
		if has then
			UI.Gradient(c, UI.Darken(color, 0.25), UI.Darken(color, 0.7))
			UI.Stroke(c, color, 3)
		else
			UI.Gradient(c, UI.Card, UI.Darker)
			UI.Stroke(c, UI.Darken(color, 0.4), 2, 0.3)
		end
		-- The real 3D pet (a dark silhouette until you've rescued one)
		local view = Instance.new("ViewportFrame")
		view.BackgroundTransparency = 1
		view.Size = UDim2.new(1, 0, 0, 72)
		view.Position = UDim2.fromOffset(0, 4)
		view.LightColor = Color3.fromRGB(255, 245, 230)
		view.Ambient = Color3.fromRGB(170, 170, 185)
		view.LightDirection = Vector3.new(-1, -1.5, -1)
		view.Parent = c
		local rig = PetModels.Build(def.id, 1)
		if not has then
			PetModels.Silhouette(rig)
		end
		rig:PivotTo(CFrame.new())
		rig.Parent = view
		local cam = Instance.new("Camera")
		cam.FieldOfView = 40
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.6, -7.5), Vector3.new(0, 0.2, 0))
		cam.Parent = view
		view.CurrentCamera = cam
		table.insert(spinning, rig)
		if not has then
			local q = UI.Label(c, "❓", UDim2.new(1, 0, 0, 40), UI.White, 40)
			q.Position = UDim2.fromOffset(0, 20)
		end
		local name = UI.Label(c, if has then def.name else "???", UDim2.new(1, -10, 0, 22), UI.White, 20)
		name.Position = UDim2.fromOffset(5, 76)
		local rarity = UI.Label(c, def.rarity, UDim2.new(1, -10, 0, 18), color, 16)
		rarity.Position = UDim2.fromOffset(5, 100)
		local extra = UI.Label(
			c,
			if has then `+{def.income}/s each` else "Rescue to discover!",
			UDim2.new(1, -10, 0, 16),
			UI.Muted,
			14
		)
		extra.Position = UDim2.fromOffset(5, 122)
		extra.Font = UI.BodyFont
		if has then
			local badge = Instance.new("TextLabel")
			badge.Size = UDim2.fromOffset(40, 24)
			badge.Position = UDim2.new(1, -46, 0, 6)
			badge.BackgroundColor3 = UI.Darker
			badge.Font = UI.Font
			badge.TextScaled = true
			badge.TextColor3 = UI.Gold
			badge.Text = `x{count}`
			badge.Parent = c
			UI.Round(badge)
		end
	end
	subtitle.Text = `{owned}/{#Pets.List} found  •  {profile.rescued} rescued`
end

-- Safety -------------------------------------------------------------------------------------

local function drawSafety()
	useList()
	local number = (player:GetAttribute("EmergencyNumber") :: string?) or "112"
	local alert = Instance.new("Frame")
	alert.Size = UDim2.new(1, -12, 0, 64)
	alert.BackgroundColor3 = UI.White
	alert.LayoutOrder = 0
	alert.Parent = list
	UI.Corner(alert, 14)
	UI.Gradient(alert, UI.Lighten(UI.Danger, 0.15), UI.Darken(UI.Danger, 0.2))
	UI.Stroke(alert, UI.White, 2, 0.3)
	UI.Padding(alert, 8)
	UI.Label(alert, `🚨 In a REAL fire: GET OUT, STAY OUT, call {number}!`, UDim2.fromScale(1, 1), UI.White, 28)

	local entries = {}
	for kind, lesson in SafetyLessons do
		table.insert(entries, { kind = kind, lesson = lesson })
	end
	table.sort(entries, function(a, b)
		return a.lesson.order < b.lesson.order
	end)

	local unlocked = 0
	for _, entry in entries do
		local has = profile.lessons[entry.kind] == true
		if has then
			unlocked += 1
		end
		local accent = if not has then UI.Muted elseif entry.lesson.isMistake then UI.Bad else UI.Good
		local c = card(80, accent, entry.lesson.order)
		UI.Padding(c, 8)
		iconBubble(c, if has then (if entry.lesson.isMistake then "⚠️" else "📘") else "🔒", accent, 62)
		local text = if has then entry.lesson.card else "Locked: keep playing to discover it!"
		local label = UI.Label(c, text, UDim2.new(1, -74, 0, 28), if has then UI.Gold else UI.Muted, 26)
		label.Position = UDim2.fromOffset(72, 0)
		label.TextXAlignment = Enum.TextXAlignment.Left
		if has then
			local tip = UI.Label(c, entry.lesson.tip, UDim2.new(1, -74, 0, 32), Color3.fromRGB(215, 222, 240), 18)
			tip.Position = UDim2.fromOffset(72, 32)
			tip.TextXAlignment = Enum.TextXAlignment.Left
			tip.Font = UI.BodyFont
		end
	end
	subtitle.Text = `{unlocked}/{#entries} Safety Cards collected`
end

-- Window ---------------------------------------------------------------------------------------

local function refreshBadges()
	local pets, lessons = countTrue(profile.pets), countTrue(profile.lessons)
	if seenPets < 0 then
		seenPets, seenLessons = pets, lessons -- first snapshot: nothing is "new"
	end
	if openTab == "Pets" then
		seenPets = pets
	elseif openTab == "Safety" then
		seenLessons = lessons
	end
	badges.Pets.Visible = pets > seenPets
	badges.Safety.Visible = lessons > seenLessons
end

local function redraw()
	if not openTab then
		return
	end
	local info = tabInfo(openTab)
	title.Text = `{info.icon} {if openTab == "Safety"
		then "Safety Cards"
		elseif openTab == "Pets" then "Pet Index"
		else "Upgrades"}`
	headerGradient.Color = ColorSequence.new(UI.Lighten(info.color, 0.2), UI.Darken(info.color, 0.2))
	for id, button in tabButtons do
		local tab = tabInfo(id :: Tab)
		UI.SetButtonColor(button, if id == openTab then tab.color else Color3.fromRGB(70, 74, 95))
	end
	clear()
	if openTab == "Shop" then
		drawShop()
	elseif openTab == "Pets" then
		drawPets()
	else
		drawSafety()
	end
	refreshBadges()
end

local function refreshSideButtons()
	for _, info in TABS do
		local parts = sideButtons[info.id]
		if parts then
			local isOpen = openTab == info.id
			parts.icon.Visible = not isOpen
			parts.cross.Visible = isOpen
			parts.label.Text = if isOpen then "Close" else info.label
			UI.SetButtonColor(parts.button, if isOpen then UI.Danger else info.color)
		end
	end
end

local function setTab(tab: Tab?)
	local wasOpen = openTab ~= nil
	openTab = tab
	refreshSideButtons()
	if tab then
		panel.Visible = true
		if not wasOpen then
			UI.Pop(panel, 0.8)
		end
		list.CanvasPosition = Vector2.zero
		redraw()
	elseif wasOpen then
		UI.Tween(UI.Scale(panel), 0.15, { Scale = 0.85 }).Completed:Connect(function()
			if openTab == nil then
				panel.Visible = false
			end
		end)
	end
end

function MenuController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Menus"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 10 -- above the HUD, hotbar and sprint bar
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Side buttons: big emoji over a label
	-- A row of three buttons right under the round minimap (top-left column).
	local side = Instance.new("Frame")
	side.BackgroundTransparency = 1
	side.Size = UDim2.fromOffset(200, 70)
	side.Parent = gui
	local sideLayout = Instance.new("UIListLayout")
	sideLayout.FillDirection = Enum.FillDirection.Horizontal
	sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	sideLayout.Padding = UDim.new(0, 6)
	sideLayout.Parent = side
	local sideScale = Instance.new("UIScale")
	sideScale.Parent = side
	-- Same scaling as the minimap (MinimapController): 6px from the top, map + pill = 240px.
	local function placeSide()
		local camera = workspace.CurrentCamera
		local s = math.clamp((if camera then camera.ViewportSize.Y else 800) / 820, 0.6, 1)
		sideScale.Scale = s
		side.Position = UDim2.fromOffset(6, 6 + 240 * s)
	end
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeSide)
	end
	placeSide()
	for _, info in TABS do
		local b = UI.Button(side, "", info.color, UDim2.fromOffset(62, 66))
		local icon = UI.Label(b, info.icon, UDim2.new(1, 0, 0.62, 0), UI.White, 34)
		icon.TextStrokeTransparency = 1
		local label = UI.Label(b, info.label, UDim2.new(1, 0, 0.36, 0), UI.White, 16)
		label.Position = UDim2.fromScale(0, 0.62)
		label.TextStrokeTransparency = 0.4
		-- While this menu is open the button shows a cross and closes it.
		local cross = UI.Cross(b, 0.42)
		cross.Position = UDim2.fromScale(0.5, 0.32)
		cross.Visible = false
		sideButtons[info.id] = { button = b, icon = icon, label = label, cross = cross }
		badges[info.id] = UI.Badge(b)
		b.Activated:Connect(function()
			setTab(if openTab == info.id then nil else info.id)
		end)
	end

	-- Window
	panel = UI.Panel(gui, "MenuPanel")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.55)
	panel.Size = UDim2.fromScale(0.55, 0.72)
	panel.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(780, 580)
	limit.MinSize = Vector2.new(320, 300)
	limit.Parent = panel

	header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 70)
	header.BackgroundColor3 = UI.White
	header.Parent = panel
	UI.Corner(header, 14)
	headerGradient = UI.Gradient(header, UI.Blue, UI.Blue)
	title = UI.Label(header, "", UDim2.new(0.6, -20, 0, 40), UI.White, 38)
	title.Position = UDim2.fromOffset(16, 6)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextStrokeTransparency = 0.3
	subtitle = UI.Label(header, "", UDim2.new(0.6, -20, 0, 20), Color3.fromRGB(235, 240, 255), 20)
	subtitle.Position = UDim2.fromOffset(16, 46)
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.Font = UI.BodyFont

	local close = UI.CloseButton(header, 46)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -12, 0.5, 0)
	close.Activated:Connect(function()
		setTab(nil)
	end)

	-- Tab strip
	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromOffset(12, 80)
	tabs.Size = UDim2.new(1, -24, 0, 40)
	tabs.Parent = panel
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.Parent = tabs
	for _, info in TABS do
		local b = UI.Button(tabs, `{info.icon} {info.label}`, info.color, UDim2.new(1 / 3, -6, 1, 0))
		tabButtons[info.id] = b
		b.Activated:Connect(function()
			setTab(info.id)
		end)
	end

	list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(8, 130)
	list.Size = UDim2.new(1, -16, 1, -140)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = UI.Muted
	list.Parent = panel
	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 4)
	listPad.PaddingBottom = UDim.new(0, 8)
	listPad.Parent = list

	-- Spin the pets in the Pet Index while it is open.
	RunService.RenderStepped:Connect(function()
		if openTab ~= "Pets" then
			return
		end
		local angle = os.clock() * 0.8
		for _, rig in spinning do
			if rig.Parent then
				rig:PivotTo(CFrame.Angles(0, angle, 0))
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.Escape and openTab then
			setTab(nil)
		end
	end)

	Remotes.ProfileChanged.OnClientEvent:Connect(function(snapshot: Types.ProfileSnapshot)
		profile = snapshot
		if openTab then
			redraw()
		else
			refreshBadges()
		end
	end)
	-- Shop buttons turn green when you can afford them.
	local lastCoinRedraw = 0
	player:GetAttributeChangedSignal("Coins"):Connect(function()
		if openTab == "Shop" and os.clock() - lastCoinRedraw > 0.5 then
			lastCoinRedraw = os.clock()
			redraw()
		end
	end)
end

return MenuController
