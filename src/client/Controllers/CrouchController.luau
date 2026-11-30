--!strict
-- Crouch toggle: C / Left Ctrl / gamepad B / on-screen button on mobile.
-- The server owns walk speed; the client only lowers the camera and plays an animation.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local ACTION = "Crouch"
local CAMERA_DROP = Vector3.new(0, -1.6, 0)

local CrouchController = {}

local crouching = false
local track: AnimationTrack? = nil

local function getHumanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function apply()
	local humanoid = getHumanoid()
	if humanoid then
		TweenService:Create(humanoid, TweenInfo.new(0.2), {
			CameraOffset = if crouching then CAMERA_DROP else Vector3.zero,
		}):Play()
	end
	if track then
		if crouching then
			track:Play(0.2)
		else
			track:Stop(0.2)
		end
	end
end

local function setCrouch(value: boolean)
	if player:GetAttribute("KnockedOut") == true then
		value = false
	end
	if value == crouching then
		return
	end
	crouching = value
	Remotes.SetCrouch:FireServer(crouching)
	apply()
end

local function onCharacter(character: Model)
	crouching = false
	track = nil
	local humanoid = character:WaitForChild("Humanoid", 10)
	if Config.CrouchAnimationId ~= "" and humanoid and humanoid:IsA("Humanoid") then
		local animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", 5)
		if animator and animator:IsA("Animator") then
			local anim = Instance.new("Animation")
			anim.AnimationId = Config.CrouchAnimationId
			track = animator:LoadAnimation(anim)
		end
	end
	-- Hide the "Help up" prompt that appears on our OWN character when knocked out.
	character.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") and d.Name == "HelpUpPrompt" then
			d.Enabled = false
		end
	end)
	apply()
end

function CrouchController.Start()
	ContextActionService:BindAction(ACTION, function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			setCrouch(not crouching)
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle(ACTION, "Crouch")
	ContextActionService:SetPosition(ACTION, UDim2.new(1, -170, 1, -150))

	player:GetAttributeChangedSignal("KnockedOut"):Connect(function()
		if player:GetAttribute("KnockedOut") == true then
			crouching = false
			apply()
		end
	end)

	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

return CrouchController
