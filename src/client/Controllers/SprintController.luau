--!strict
-- Sprint: hold Left Shift (gamepad: left stick click; phones: the SPRINT button) to run
-- faster while you have stamina. The server owns speed and stamina (player attributes
-- "Sprinting" and "Stamina"); this controller sends the key state and draws the ⚡ bar
-- next to the extinguisher button.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UI = require(script.Parent.Parent.UI)

local player = Players.LocalPlayer
local ACTION = "Sprint"
local SPRINT_FOV = 78
local NORMAL_FOV = 70

local SprintController = {}

local wantSprint = false

local function send(value: boolean)
	if value == wantSprint then
		return
	end
	wantSprint = value
	Remotes.SetSprint:FireServer(value)
end

function SprintController.Start()
	-- Phones get a toggle button; keyboard/gamepad hold the key.
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	ContextActionService:BindAction(ACTION, function(_, inputState, input)
		if input.UserInputType == Enum.UserInputType.Touch then
			if inputState == Enum.UserInputState.Begin then
				send(not wantSprint)
			end
		elseif inputState == Enum.UserInputState.Begin then
			send(true)
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			send(false)
		end
		return Enum.ContextActionResult.Pass
	end, touch, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	if touch then
		ContextActionService:SetTitle(ACTION, "Sprint")
		ContextActionService:SetPosition(ACTION, UDim2.new(1, -250, 1, -150))
	end

	-- Holding Shift when stamina comes back: ask again so sprint resumes by itself.
	player:GetAttributeChangedSignal("Stamina"):Connect(function()
		local stamina = (player:GetAttribute("Stamina") :: number?) or 0
		if
			wantSprint
			and player:GetAttribute("Sprinting") ~= true
			and stamina >= Config.Sprint.MinToStart
			and player:GetAttribute("Crouching") ~= true
		then
			Remotes.SetSprint:FireServer(true)
		end
	end)

	-- ⚡ bar: a vertical meter to the right of the extinguisher button.
	local gui = Instance.new("ScreenGui")
	gui.Name = "Sprint"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0, 1)
	frame.Position = UDim2.new(0.5, 54, 1, -40)
	frame.Size = UDim2.fromOffset(22, 80)
	frame.BackgroundColor3 = UI.Darker
	frame.BackgroundTransparency = 0.15
	frame.Parent = gui
	UI.Round(frame)
	local stroke = UI.Stroke(frame, UI.White, 2, 0.3)
	-- Full-size rounded fill, inset inside the border; UI.MaskFill hides the empty part
	-- (shrinking a rounded frame would poke out of the border when nearly empty).
	local fill = Instance.new("Frame")
	fill.Position = UDim2.fromOffset(3, 3)
	fill.Size = UDim2.new(1, -6, 1, -6)
	fill.BackgroundColor3 = UI.White
	fill.BorderSizePixel = 0
	fill.Parent = frame
	UI.Round(fill)
	local gradient = UI.Gradient(fill, Color3.fromRGB(255, 240, 120), Color3.fromRGB(255, 170, 30))
	local icon = UI.Label(frame, "⚡", UDim2.fromOffset(26, 26), UI.White, 24)
	icon.AnchorPoint = Vector2.new(0.5, 1)
	icon.Position = UDim2.new(0.5, 0, 0, -2)
	local keyHint = UI.Label(frame, if touch then "" else "Shift", UDim2.fromOffset(44, 16), UI.Muted, 13)
	keyHint.AnchorPoint = Vector2.new(0.5, 0)
	keyHint.Position = UDim2.new(0.5, 0, 1, 4)

	local shown, target = 1, 1
	local function refresh()
		local stamina = (player:GetAttribute("Stamina") :: number?) or Config.Sprint.MaxStamina
		local alpha = math.clamp(stamina / Config.Sprint.MaxStamina, 0, 1)
		target = alpha
		local low = stamina < Config.Sprint.MinToStart
		gradient.Color = if low
			then ColorSequence.new(Color3.fromRGB(255, 120, 100), Color3.fromRGB(200, 40, 40))
			else ColorSequence.new(Color3.fromRGB(255, 240, 120), Color3.fromRGB(255, 170, 30))
		local sprinting = player:GetAttribute("Sprinting") == true
		stroke.Color = if sprinting then UI.Gold elseif low then UI.Danger else UI.White
		stroke.Transparency = if sprinting then 0 else 0.3
		if stamina <= 0.5 and wantSprint then
			UI.Pop(frame, 1.25) -- empty: little shake to say "rest first"
		end
	end
	-- Smoothly move the visible level toward the target.
	RunService.RenderStepped:Connect(function(dt: number)
		if math.abs(shown - target) > 0.001 then
			shown += (target - shown) * math.min(1, dt * 12)
			UI.MaskFill(gradient, shown, true)
		end
	end)
	UI.MaskFill(gradient, shown, true)
	player:GetAttributeChangedSignal("Stamina"):Connect(refresh)
	player:GetAttributeChangedSignal("Sprinting"):Connect(function()
		refresh()
		local camera = workspace.CurrentCamera
		if camera then
			local on = player:GetAttribute("Sprinting") == true
			TweenService:Create(camera, TweenInfo.new(0.3), { FieldOfView = if on then SPRINT_FOV else NORMAL_FOV })
				:Play()
		end
	end)
	refresh()

	player.CharacterAdded:Connect(function()
		wantSprint = false
	end)
end

return SprintController
