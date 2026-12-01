--!strict
-- 🏆 Leaderboard (Tab or the 🏆 button in the right column).
--   * This server: everyone here ranked by pets rescued, with fires put out, waves
--     survived and Safety Cards (from each player's leaderstats, set by DataService).
--   * All-time: top 10 pet rescuers ever (ReplicatedStorage attribute "TopRescued",
--     from an OrderedDataStore; only works in a published game with API access).

local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(script.Parent.Parent.UI)

local player = Players.LocalPlayer

type Tab = "Server" | "AllTime"
type Column = { key: string, icon: string, label: string }

local COLUMNS: { Column } = {
	{ key = "Rescued", icon = "🐾", label = "Pets" },
	{ key = "Fires", icon = "🧯", label = "Fires" },
	{ key = "Survived", icon = "🛡️", label = "Waves" },
	{ key = "Cards", icon = "📘", label = "Cards" },
}
local MEDALS = { "🥇", "🥈", "🥉" }
local GOLD = Color3.fromRGB(255, 190, 40)

local LeaderboardController = {}

local open = false
local tab: Tab = "Server"
local panel: Frame
local list: ScrollingFrame
local subtitle: TextLabel
local tabButtons: { [string]: TextButton } = {}

local function stat(p: Player, name: string): number
	local stats = p:FindFirstChild("leaderstats")
	local v = stats and stats:FindFirstChild(name)
	return if v and v:IsA("IntValue") then v.Value else 0
end

local function text(
	parent: Instance,
	value: string,
	size: UDim2,
	position: UDim2,
	color: Color3?,
	textSize: number?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.Font = UI.Font
	l.TextSize = textSize or 18
	l.TextColor3 = color or UI.White
	l.TextStrokeTransparency = 0.7
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Text = value
	l.Parent = parent
	return l
end

local function headshot(parent: Instance, userId: number, x: number)
	local img = Instance.new("ImageLabel")
	img.Size = UDim2.fromOffset(34, 34)
	img.Position = UDim2.new(0, x, 0.5, -17)
	img.BackgroundColor3 = UI.Darker
	img.Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=48&h=48`
	img.Parent = parent
	UI.Round(img)
end

-- Gold / silver / bronze frames for places 1-3.
local PODIUM: { { color: Color3, dark: Color3 } } = {
	{ color = Color3.fromRGB(255, 200, 50), dark = Color3.fromRGB(110, 80, 10) }, -- gold
	{ color = Color3.fromRGB(210, 218, 230), dark = Color3.fromRGB(70, 78, 95) }, -- silver
	{ color = Color3.fromRGB(215, 135, 65), dark = Color3.fromRGB(95, 50, 20) }, -- bronze
}

-- `place` is 1, 2, 3... (rows 1-3 get medal frames). Your own row gets a "YOU" tag.
local function row(place: number, isMe: boolean): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -10, 0, if place <= 3 then 50 else 44)
	f.LayoutOrder = place
	f.BackgroundColor3 = UI.White
	f.Parent = list
	UI.Corner(f, 12)
	local podium = PODIUM[place]
	if podium then
		UI.Gradient(f, podium.dark, UI.Darken(podium.dark, 0.45), 0)
		UI.Stroke(f, podium.color, 3)
	else
		local base = if isMe then Color3.fromRGB(70, 60, 25) else UI.Card
		UI.Gradient(f, base, UI.Darken(base, 0.15), 0)
		if isMe then
			UI.Stroke(f, GOLD, 2)
		end
	end
	if isMe then
		local tag = Instance.new("TextLabel")
		-- Inside the row (a tag hanging over the edge would be cropped by the list),
		-- at the end of the name column.
		tag.AnchorPoint = Vector2.new(1, 0.5)
		tag.Position = UDim2.new(0.5, -6, 0.5, 0)
		tag.Size = UDim2.fromOffset(38, 16)
		tag.BackgroundColor3 = GOLD
		tag.Font = UI.Font
		tag.TextSize = 11
		tag.TextColor3 = Color3.fromRGB(60, 35, 0)
		tag.Text = "YOU"
		tag.ZIndex = 3
		tag.Parent = f
		UI.Round(tag)
	end
	return f
end

local function rank(parent: Instance, n: number)
	local label = text(
		parent,
		MEDALS[n] or `#{n}`,
		UDim2.new(0, 40, 1, 0), -- fills the row height (podium rows are taller)
		UDim2.fromOffset(4, 0),
		UI.Muted,
		if n <= 3 then 28 else 18
	)
	label.TextXAlignment = Enum.TextXAlignment.Center
end

local function clear()
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function drawServer()
	-- Column header
	local head = Instance.new("Frame")
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, -10, 0, 22)
	head.LayoutOrder = 0
	head.Parent = list
	text(head, "Player", UDim2.new(0.4, 0, 1, 0), UDim2.fromOffset(86, 0), UI.Muted, 14).TextXAlignment =
		Enum.TextXAlignment.Left
	for i, column in COLUMNS do
		local l = text(
			head,
			`{column.icon} {column.label}`,
			UDim2.new(0.12, 0, 1, 0),
			UDim2.new(0.5 + (i - 1) * 0.125, 0, 0, 0),
			UI.Muted,
			14
		)
		l.TextXAlignment = Enum.TextXAlignment.Center
	end

	local players = Players:GetPlayers()
	table.sort(players, function(a, b)
		local ra, rb = stat(a, "Rescued"), stat(b, "Rescued")
		if ra ~= rb then
			return ra > rb
		end
		return stat(a, "Fires") > stat(b, "Fires")
	end)
	for i, p in players do
		local r = row(i, p == player)
		rank(r, i)
		headshot(r, p.UserId, 46)
		local name = text(
			r,
			p.DisplayName,
			UDim2.new(0.5, if p == player then -138 else -90, 1, 0), -- room for the YOU tag
			UDim2.fromOffset(86, 0),
			if p == player then GOLD else UI.White
		)
		name.TextXAlignment = Enum.TextXAlignment.Left
		for c, column in COLUMNS do
			local value = text(
				r,
				tostring(stat(p, column.key)),
				UDim2.new(0.12, 0, 1, 0),
				UDim2.new(0.5 + (c - 1) * 0.125, 0, 0, 0),
				if c == 1 then GOLD else UI.White,
				20
			)
			value.TextXAlignment = Enum.TextXAlignment.Center
		end
	end
	subtitle.Text = `{#players} player{if #players == 1 then "" else "s"} here  •  ranked by pets rescued`
end

local function drawAllTime()
	local raw = ReplicatedStorage:GetAttribute("TopRescued")
	local ok, data = pcall(function()
		return HttpService:JSONDecode(if typeof(raw) == "string" then raw else "[]")
	end)
	local entries: { any } = if ok and typeof(data) == "table" then data :: { any } else {}
	if #entries == 0 then
		local info = text(
			list,
			"No all-time records yet.\nThey save in the published game (not in a Studio test without API access).",
			UDim2.new(1, -20, 0, 80),
			UDim2.new(),
			UI.Muted,
			18
		)
		info.TextWrapped = true
		info.LayoutOrder = 1
		subtitle.Text = "Top 10 pet rescuers ever"
		return
	end
	for i, entry in entries do
		local userId = tonumber(entry.userId) or 0
		local r = row(i, userId == player.UserId)
		rank(r, i)
		headshot(r, userId, 46)
		local name = text(
			r,
			tostring(entry.name),
			UDim2.new(0.5, if userId == player.UserId then -138 else -90, 1, 0), -- room for the YOU tag
			UDim2.fromOffset(86, 0),
			if userId == player.UserId then GOLD else UI.White
		)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local value = text(
			r,
			`🐾 {UI.Short(tonumber(entry.value) or 0)}`,
			UDim2.new(0.3, 0, 1, 0),
			UDim2.new(0.68, 0, 0, 0),
			GOLD,
			22
		)
		value.TextXAlignment = Enum.TextXAlignment.Right
	end
	subtitle.Text = "Top 10 pet rescuers ever"
end

local function redraw()
	if not open then
		return
	end
	clear()
	for id, button in tabButtons do
		UI.SetButtonColor(button, if id == tab then GOLD else Color3.fromRGB(70, 74, 95))
	end
	if tab == "Server" then
		drawServer()
	else
		drawAllTime()
	end
end

local function setOpen(value: boolean)
	open = value
	panel.Visible = value
	if value then
		UI.Pop(panel, 0.85)
		redraw()
	end
end

function LeaderboardController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Leaderboard"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 10 -- above the HUD, hotbar and sprint bar
	gui.Parent = player:WaitForChild("PlayerGui")

	panel = UI.Panel(gui, "LeaderboardPanel")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.53)

	panel.Visible = false
	UI.ResponsiveWindow(panel, Vector2.new(720, 560))

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 66)
	header.BackgroundColor3 = UI.White
	header.Parent = panel
	UI.Corner(header, 14)
	UI.Gradient(header, Color3.fromRGB(255, 205, 80), Color3.fromRGB(215, 140, 20))
	local title = UI.Label(header, "🏆 Leaderboard", UDim2.new(0.7, -16, 0, 36), UI.White, 34)
	title.Position = UDim2.fromOffset(16, 4)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextStrokeTransparency = 0.3
	subtitle = UI.Label(header, "", UDim2.new(0.8, -16, 0, 20), Color3.fromRGB(255, 245, 220), 18)
	subtitle.Position = UDim2.fromOffset(16, 40)
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.Font = UI.BodyFont
	local close = UI.CloseButton(header, 44)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -12, 0.5, 0)
	close.Activated:Connect(function()
		setOpen(false)
	end)

	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromOffset(12, 76)
	tabs.Size = UDim2.new(1, -24, 0, 36)
	tabs.Parent = panel
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.Parent = tabs
	for _, info in { { id = "Server", label = "👥 This server" }, { id = "AllTime", label = "🌍 All-time" } } do
		local b = UI.Button(tabs, info.label, GOLD, UDim2.new(0.5, -4, 1, 0))
		tabButtons[info.id] = b
		b.Activated:Connect(function()
			tab = info.id :: Tab
			redraw()
		end)
	end

	list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(12, 122)
	list.Size = UDim2.new(1, -24, 1, -134)
	list.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 6
	list.Parent = panel
	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 4)
	listPad.PaddingBottom = UDim.new(0, 16) -- room after the last row
	listPad.Parent = list
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Parent = list

	-- 🏆 button in the HUD's right column (under the stats)
	task.spawn(function()
		local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", 10)
		local column = hud and hud:WaitForChild("RightColumn", 10)
		if not column then
			return
		end
		local button = UI.Button(column, "🏆 Top  (Tab)", GOLD, UDim2.fromOffset(150, 34))
		button.LayoutOrder = 10
		button.Activated:Connect(function()
			setOpen(not open)
		end)
	end)

	ContextActionService:BindAction("ToggleLeaderboard", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			setOpen(not open)
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Tab)

	-- Live refresh while open
	task.spawn(function()
		while true do
			task.wait(1)
			if open then
				redraw()
			end
		end
	end)
end

return LeaderboardController
