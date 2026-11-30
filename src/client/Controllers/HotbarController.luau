--!strict
-- Our own tool button instead of Roblox's default backpack bar:
-- a round 🧯 button (or Config.ExtinguisherIcon), key hint, and a sprays-left pill.
-- Click it, press 1 / Q, or gamepad D-pad up to equip / unequip.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Config = require(ReplicatedStorage.Shared.Config)
local UI = require(script.Parent.Parent.UI)

local player = Players.LocalPlayer
local TOOL_NAME = "Extinguisher"

local HotbarController = {}

local function findTool(): (Tool?, boolean)
	local character = player.Character
	local held = character and character:FindFirstChild(TOOL_NAME)
	if held and held:IsA("Tool") then
		return held, true
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local stored = backpack and backpack:FindFirstChild(TOOL_NAME)
	if stored and stored:IsA("Tool") then
		return stored, false
	end
	return nil, false
end

local function toggle()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool, equipped = findTool()
	if not (humanoid and tool) or player:GetAttribute("KnockedOut") == true then
		return
	end
	if equipped then
		humanoid:UnequipTools()
	else
		humanoid:EquipTool(tool)
	end
end

function HotbarController.Start()
	-- Retry: SetCoreGuiEnabled can fail if the core scripts aren't ready yet.
	task.spawn(function()
		for _ = 1, 10 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
				break
			end
			task.wait(0.5)
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "Hotbar"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Holder scales with the screen (smaller on phones); the button keeps its own UIScale
	-- for the hover/press animation.
	local holder = Instance.new("Frame")
	holder.Name = "ExtinguisherHolder"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Size = UDim2.fromOffset(80, 80)
	holder.Parent = gui
	local holderScale = Instance.new("UIScale")
	holderScale.Parent = holder
	UI.OnResize(function()
		local f = UI.ScreenScale()
		holderScale.Scale = f
		holder.Position = UDim2.new(0.5, 0, 1, -math.floor(34 * f))
	end)

	local button = Instance.new("TextButton")
	button.Name = "ExtinguisherSlot"
	button.Size = UDim2.fromScale(1, 1)
	button.BackgroundColor3 = UI.White
	button.AutoButtonColor = false
	button.Text = ""
	button.Parent = holder
	UI.Round(button)
	local gradient = UI.Gradient(button, Color3.fromRGB(255, 110, 90), Color3.fromRGB(170, 20, 25))
	local stroke = UI.Stroke(button, UI.White, 3)
	UI.Interactive(button)

	if Config.ExtinguisherIcon ~= "" then
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.fromScale(0.75, 0.75)
		image.Image = Config.ExtinguisherIcon
		image.Parent = button
	else
		local icon = UI.Label(button, "🧯", UDim2.fromScale(0.72, 0.72), UI.White, 60)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.48)
		icon.TextStrokeTransparency = 1
	end

	local key = Instance.new("TextLabel")
	key.Size = UDim2.fromOffset(24, 24)
	key.Position = UDim2.fromOffset(-4, -4)
	key.BackgroundColor3 = UI.Darker
	key.Font = UI.Font
	key.TextScaled = true
	key.TextColor3 = UI.White
	key.Text = "1"
	key.Parent = button
	UI.Round(key)
	UI.Stroke(key, UI.White, 1.5, 0.3)

	local chargesPill = Instance.new("TextLabel")
	chargesPill.AnchorPoint = Vector2.new(0.5, 0)
	chargesPill.Position = UDim2.new(0.5, 0, 1, 4)
	chargesPill.Size = UDim2.fromOffset(96, 24)
	chargesPill.BackgroundColor3 = UI.Darker
	chargesPill.BackgroundTransparency = 0.15
	chargesPill.Font = UI.Font
	chargesPill.TextScaled = true
	chargesPill.TextColor3 = UI.White
	chargesPill.Parent = button
	UI.Round(chargesPill)

	button.Activated:Connect(toggle)
	ContextActionService:BindAction("ToggleExtinguisher", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			toggle()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.One, Enum.KeyCode.Q, Enum.KeyCode.DPadUp)

	-- Keep the button in sync with the tool (charges, equipped glow, empty = grey).
	local watched: Tool? = nil
	local function refresh()
		local tool, equipped = findTool()
		holder.Visible = tool ~= nil
		if not tool then
			return
		end
		local charges = (tool:GetAttribute("Charges") :: number?) or 0
		chargesPill.Text = if charges > 0 then `💨 {charges} sprays` else "EMPTY: refill 🚒"
		chargesPill.TextColor3 = if charges > 0 then UI.White else UI.Bad
		gradient.Color = if charges > 0
			then ColorSequence.new(Color3.fromRGB(255, 110, 90), Color3.fromRGB(170, 20, 25))
			else ColorSequence.new(Color3.fromRGB(130, 130, 140), Color3.fromRGB(70, 70, 80))
		stroke.Color = if equipped then UI.Gold else UI.White
		stroke.Thickness = if equipped then 5 else 3
		if watched ~= tool then
			watched = tool
			tool:GetAttributeChangedSignal("Charges"):Connect(function()
				refresh()
				UI.Pop(chargesPill, 1.3)
			end)
		end
	end

	local function watchContainer(container: Instance)
		container.ChildAdded:Connect(refresh)
		container.ChildRemoved:Connect(refresh)
	end
	local function onCharacter(character: Model)
		watchContainer(character)
		local backpack = player:WaitForChild("Backpack", 10)
		if backpack then
			watchContainer(backpack)
		end
		refresh()
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	refresh()
end

return HotbarController
