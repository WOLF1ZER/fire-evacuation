--!strict
-- Three menus: 🛒 Shop (upgrades), 🐾 Pets (index), 📘 Safety Cards (lessons learned).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pets = require(ReplicatedStorage.Shared.Pets)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SafetyLessons = require(ReplicatedStorage.Shared.SafetyLessons)
local Types = require(ReplicatedStorage.Shared.Types)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)
local UI = require(script.Parent.Parent.UI)

local player = Players.LocalPlayer

type Tab = "Shop" | "Pets" | "Safety"

local MenuController = {}

local profile: Types.ProfileSnapshot = { upgrades = {}, pets = {}, lessons = {}, rescued = 0 }
local openTab: Tab? = nil

local panel: Frame
local title: TextLabel
local list: ScrollingFrame

local function clear()
	for _, child in list:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function row(height: number): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -8, 0, height)
	f.BackgroundColor3 = Color3.fromRGB(40, 44, 60)
	f.Parent = list
	UI.Corner(f, 10)
	UI.Padding(f, 6)
	return f
end

local function drawShop()
	title.Text = "🛒 Upgrades"
	local coins = (player:GetAttribute("Coins") :: number?) or 0
	for i, def in Upgrades.List do
		local level = profile.upgrades[def.id] or 0
		local maxed = level >= def.maxLevel
		local cost = if maxed then 0 else Upgrades.Cost(def.id, level)
		local r = row(64)
		r.LayoutOrder = i
		local name = UI.Label(r, `{def.icon} {def.name}  (Lv {level}/{def.maxLevel})`, UDim2.new(0.64, 0, 0.5, 0))
		name.TextXAlignment = Enum.TextXAlignment.Left
		local now = def.describe(level)
		local nextText = if maxed then "MAX" else `{now} → {def.describe(level + 1)}`
		local desc = UI.Label(r, nextText, UDim2.new(0.64, 0, 0.45, 0), Color3.fromRGB(190, 200, 220))
		desc.Position = UDim2.fromScale(0, 0.55)
		desc.TextXAlignment = Enum.TextXAlignment.Left
		local canBuy = not maxed and coins >= cost
		local button = UI.Button(
			r,
			if maxed then "MAX" else `💰 {UI.Short(cost)}`,
			if canBuy then UI.Good else Color3.fromRGB(90, 90, 100),
			UDim2.new(0.33, 0, 1, 0)
		)
		button.Position = UDim2.fromScale(0.67, 0)
		button.Activated:Connect(function()
			if not maxed then
				Remotes.BuyUpgrade:FireServer(def.id)
			end
		end)
	end
end

local function drawPets()
	local owned = 0
	for i, def in Pets.List do
		local count = profile.pets[def.id] or 0
		if count > 0 then
			owned += 1
		end
		local r = row(48)
		r.LayoutOrder = i
		local color = Pets.RarityColors[def.rarity]
		local text = if count > 0
			then `{def.emoji} {def.name}  x{count}   +{def.income}/s each`
			else `❓ ???  ({def.rarity}, rescue one to discover!)`
		local label = UI.Label(r, text, UDim2.fromScale(0.75, 1))
		label.TextXAlignment = Enum.TextXAlignment.Left
		local rarity = UI.Label(r, def.rarity, UDim2.fromScale(0.25, 1), color)
		rarity.Position = UDim2.fromScale(0.75, 0)
	end
	title.Text = `🐾 Pet Index {owned}/{#Pets.List}  •  Rescued: {profile.rescued}`
end

local function drawSafety()
	local number = (player:GetAttribute("EmergencyNumber") :: string?) or "112"
	local header = row(56)
	header.LayoutOrder = 0
	header.BackgroundColor3 = UI.Danger
	UI.Label(header, `In a REAL fire: GET OUT, STAY OUT, call {number}!`, UDim2.fromScale(1, 1))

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
		local r = row(58)
		r.LayoutOrder = entry.lesson.order
		local text = if has then `📘 {entry.lesson.card}` else "🔒 Locked: keep playing to discover it!"
		local label =
			UI.Label(r, text, UDim2.new(1, 0, 0.55, 0), if has then UI.Gold else Color3.fromRGB(150, 150, 160))
		label.TextXAlignment = Enum.TextXAlignment.Left
		if has then
			local tip = UI.Label(r, entry.lesson.tip, UDim2.new(1, 0, 0.45, 0), Color3.fromRGB(210, 215, 230))
			tip.Position = UDim2.fromScale(0, 0.55)
			tip.TextXAlignment = Enum.TextXAlignment.Left
		end
	end
	title.Text = `📘 Safety Cards {unlocked}/{#entries}`
end

local function redraw()
	if not openTab then
		panel.Visible = false
		return
	end
	panel.Visible = true
	clear()
	if openTab == "Shop" then
		drawShop()
	elseif openTab == "Pets" then
		drawPets()
	else
		drawSafety()
	end
end

local function toggle(tab: Tab)
	openTab = if openTab == tab then nil else tab
	redraw()
end

function MenuController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Menus"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Side buttons
	local buttons = Instance.new("Frame")
	buttons.BackgroundTransparency = 1
	buttons.Position = UDim2.new(0, 12, 0.5, -40)
	buttons.Size = UDim2.new(0, 120, 0, 170)
	buttons.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.Parent = buttons
	UI.Button(buttons, "🛒 Shop", Color3.fromRGB(60, 150, 230), UDim2.new(1, 0, 0, 48)).Activated:Connect(function()
		toggle("Shop")
	end)
	UI.Button(buttons, "🐾 Pets", Color3.fromRGB(230, 140, 50), UDim2.new(1, 0, 0, 48)).Activated:Connect(function()
		toggle("Pets")
	end)
	UI.Button(buttons, "📘 Safety", Color3.fromRGB(80, 170, 100), UDim2.new(1, 0, 0, 48)).Activated:Connect(function()
		toggle("Safety")
	end)

	-- Panel
	panel = UI.Panel(gui, "MenuPanel")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.52)
	panel.Size = UDim2.fromScale(0.46, 0.66)
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	UI.Padding(panel, 12)
	title = UI.Label(panel, "", UDim2.new(0.85, 0, 0, 40))
	title.TextXAlignment = Enum.TextXAlignment.Left
	local close = UI.Button(panel, "✕", UI.Danger, UDim2.new(0, 40, 0, 40))
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Activated:Connect(function()
		openTab = nil
		redraw()
	end)
	list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.Position = UDim2.new(0, 0, 0, 50)
	list.Size = UDim2.new(1, 0, 1, -50)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 6
	list.Parent = panel
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list

	Remotes.ProfileChanged.OnClientEvent:Connect(function(snapshot: Types.ProfileSnapshot)
		profile = snapshot
		redraw()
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
