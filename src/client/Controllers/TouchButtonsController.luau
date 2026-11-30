--!strict
-- Phone/tablet buttons for Crouch (slide when running) and Sprint, placed just above
-- Roblox's jump button and sized like it. Round, with an icon and a small label; they
-- light up while crouching / sprinting. (Keyboard and gamepad use keys instead.)

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local UI = require(script.Parent.Parent.UI)
local CrouchController = require(script.Parent.CrouchController)
local SprintController = require(script.Parent.SprintController)

local player = Players.LocalPlayer

local TouchButtonsController = {}

type Button = { button: TextButton, stroke: UIStroke, gradient: UIGradient }

local function makeButton(parent: Instance, icon: string, label: string): Button
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.BackgroundColor3 = UI.White
	b.BackgroundTransparency = 0.15
	b.AutoButtonColor = false
	b.Text = ""
	b.Parent = parent
	UI.Round(b)
	local gradient = UI.Gradient(b, Color3.fromRGB(70, 75, 95), Color3.fromRGB(25, 27, 38))
	local stroke = UI.Stroke(b, UI.White, 2.5, 0.25)
	local iconLabel = Instance.new("TextLabel")
	iconLabel.BackgroundTransparency = 1
	iconLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	iconLabel.Position = UDim2.fromScale(0.5, 0.4)
	iconLabel.Size = UDim2.fromScale(0.5, 0.5)
	iconLabel.TextScaled = true
	iconLabel.Text = icon
	iconLabel.Parent = b
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.AnchorPoint = Vector2.new(0.5, 0)
	text.Position = UDim2.fromScale(0.5, 0.66)
	text.Size = UDim2.fromScale(0.85, 0.22)
	text.Font = UI.Font
	text.TextScaled = true
	text.TextColor3 = UI.White
	text.TextStrokeTransparency = 0.4
	text.Text = label
	text.Parent = b
	UI.Interactive(b)
	return { button = b, stroke = stroke, gradient = gradient }
end

local function setActive(btn: Button, on: boolean, color: Color3)
	btn.stroke.Color = if on then color else UI.White
	btn.stroke.Transparency = if on then 0 else 0.25
	btn.gradient.Color = if on
		then ColorSequence.new(UI.Lighten(color, 0.15), UI.Darken(color, 0.35))
		else ColorSequence.new(Color3.fromRGB(70, 75, 95), Color3.fromRGB(25, 27, 38))
end

function TouchButtonsController.Start()
	if not UserInputService.TouchEnabled then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchButtons"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local crouch = makeButton(gui, "⬇️", "Crouch")
	local sprint = makeButton(gui, "⚡", "Sprint")
	crouch.button.Activated:Connect(CrouchController.Press)
	sprint.button.Activated:Connect(SprintController.Toggle)

	local function refresh()
		setActive(crouch, player:GetAttribute("Crouching") == true, Color3.fromRGB(80, 170, 255))
		setActive(sprint, player:GetAttribute("Sprinting") == true, UI.Gold)
	end
	player:GetAttributeChangedSignal("Crouching"):Connect(refresh)
	player:GetAttributeChangedSignal("Sprinting"):Connect(refresh)
	refresh()

	-- Place above Roblox's jump button (read its real spot when it exists).
	local function place()
		local camera = workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(800, 400)
		local jumpPos: Vector2, jumpSize: number
		local touchGui = playerGui:FindFirstChild("TouchGui")
		local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
		local jump = frame and frame:FindFirstChild("JumpButton")
		if touchGui and touchGui:IsA("ScreenGui") and jump and jump:IsA("GuiObject") and jump.AbsoluteSize.X > 0 then
			gui.IgnoreGuiInset = touchGui.IgnoreGuiInset -- same coordinate origin as the jump button
			jumpPos, jumpSize = jump.AbsolutePosition, jump.AbsoluteSize.X
		else
			-- Roblox's default layout: small screens 70px at (-95, -90), else 120px at (-170, -210)
			local small = math.min(viewport.X, viewport.Y) <= 500
			jumpSize = if small then 70 else 120
			jumpPos = if small
				then Vector2.new(viewport.X - 95, viewport.Y - 90)
				else Vector2.new(viewport.X - 170, viewport.Y - 210)
		end
		local size = math.floor(jumpSize * 0.62)
		local gap = math.floor(jumpSize * 0.12)
		crouch.button.Size = UDim2.fromOffset(size, size)
		sprint.button.Size = UDim2.fromOffset(size, size)
		-- Sprint right above the jump button, Crouch up and to its left.
		sprint.button.Position = UDim2.fromOffset(jumpPos.X + jumpSize * 0.55, jumpPos.Y - gap - size / 2)
		crouch.button.Position = UDim2.fromOffset(jumpPos.X - size * 0.6 - gap, jumpPos.Y - size * 0.1)
	end
	UI.OnResize(place)
	-- The jump button appears with the character; check again now and then.
	task.spawn(function()
		while true do
			task.wait(1)
			place()
		end
	end)
end

return TouchButtonsController
