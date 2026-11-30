--!strict
-- Crouch toggle + slide: C / Left Ctrl / gamepad B / on-screen button on mobile.
--   * Standing still or walking slowly: toggles crouch.
--   * Running: SLIDE! A quick burst forward that ends crouched (great for diving under smoke).
-- The server owns walk speed and decides what counts as crouching; the client only
-- lowers the camera, pushes the character during a slide and plays effects.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CrouchPose = require(script.Parent.Parent.CrouchPose)
local SlidePose = require(script.Parent.Parent.SlidePose)
local Sounds = require(script.Parent.Parent.Sounds)
local UI = require(script.Parent.Parent.UI)

local player = Players.LocalPlayer
local ACTION = "Crouch"
local CAMERA_DROP = Vector3.new(0, -1.8, 0)
local SLIDE_CAMERA_DROP = Vector3.new(0, -2.3, 0)

local CrouchController = {}

local crouching = false
local sliding = false
local lastSlide = 0
local track: AnimationTrack? = nil

local function getHumanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

-- A little puff of dust at the feet when you drop down.
local function dustPuff()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local a = Instance.new("Attachment")
	a.Position = Vector3.new(0, -2.8, 0)
	a.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(210, 205, 195))
	e.Size = NumberSequence.new(0.6, 2.2)
	e.Transparency = NumberSequence.new(0.4, 1)
	e.Lifetime = NumberRange.new(0.35, 0.6)
	e.Speed = NumberRange.new(4, 7)
	e.SpreadAngle = Vector2.new(80, 10)
	e.EmissionDirection = Enum.NormalId.Front
	e.Parent = a
	e:Emit(14)
	e.EmissionDirection = Enum.NormalId.Back
	e:Emit(14)
	Sounds.Play("Crouch")
	task.delay(1, function()
		a:Destroy()
	end)
end

local function apply()
	CrouchPose.SetLocal(crouching)
	local humanoid = getHumanoid()
	if humanoid and not sliding then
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
	if crouching then
		dustPuff()
	end
end

local function canSlide(humanoid: Humanoid): boolean
	return not crouching
		and not sliding
		and os.clock() - lastSlide >= Config.Slide.CooldownSeconds
		and humanoid.MoveDirection.Magnitude > 0.5
		and humanoid.FloorMaterial ~= Enum.Material.Air
		and humanoid.WalkSpeed > 0
		and ((player:GetAttribute("Stamina") :: number?) or 0) >= Config.Slide.StaminaCost
end

local function slide(humanoid: Humanoid)
	local character = humanoid.Parent
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		setCrouch(true)
		return
	end
	sliding = true
	lastSlide = os.clock()
	local move = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z)
	if move.Magnitude < 0.1 then
		move = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	local direction = move.Unit
	-- Read the speed BEFORE crouching (the server lowers WalkSpeed when we crouch).
	local startSpeed = humanoid.WalkSpeed * Config.Slide.SpeedMultiplier
	local endSpeed = humanoid.WalkSpeed * Config.Player.CrouchSpeedFactor
	setCrouch(true)
	Remotes.Slide:FireServer() -- pays stamina + shows the slide pose to other players
	SlidePose.Play(character :: Model, Config.Slide.Seconds)

	-- Push along the floor with a LinearVelocity in the XZ plane (gravity still works).
	local attachment = Instance.new("Attachment")
	attachment.Name = "SlideAttachment"
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	push.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	push.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	-- Strong enough for any avatar (heavy custom rigs too); walls still stop you.
	push.MaxForce = 1e7
	push.Parent = root

	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(200, 195, 185))
	dust.Size = NumberSequence.new(0.8, 2.5)
	dust.Transparency = NumberSequence.new(0.5, 1)
	dust.Lifetime = NumberRange.new(0.4, 0.7)
	dust.Speed = NumberRange.new(1, 3)
	dust.Rate = 50
	dust.Parent = attachment
	attachment.Position = Vector3.new(0, -2.6, 0)

	local camera = workspace.CurrentCamera
	TweenService:Create(humanoid, TweenInfo.new(0.12), { CameraOffset = SLIDE_CAMERA_DROP }):Play()
	TweenService:Create(camera, TweenInfo.new(0.15), { FieldOfView = 80 }):Play()
	Sounds.Play("Slide")

	local elapsed = 0
	local conn: RBXScriptConnection
	local function finish()
		conn:Disconnect()
		push:Destroy()
		dust.Enabled = false
		task.delay(0.8, function()
			attachment:Destroy()
		end)
		TweenService:Create(camera, TweenInfo.new(0.3), { FieldOfView = 70 }):Play()
		sliding = false
		apply()
	end
	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		local alpha = math.clamp(elapsed / Config.Slide.Seconds, 0, 1)
		if alpha >= 1 or player:GetAttribute("KnockedOut") == true or humanoid.Health <= 0 or root.Parent == nil then
			finish()
			return
		end
		-- Ease out: fast at first, then settles into crouch speed.
		local speed = startSpeed + (endSpeed - startSpeed) * (1 - (1 - alpha) ^ 2)
		push.PlaneVelocity = Vector2.new(direction.X, direction.Z) * speed
	end)
end

local function onCharacter(character: Model)
	crouching = false
	sliding = false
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
	apply()
end

-- Crouch key / phone button: slide when running, otherwise toggle crouch.
function CrouchController.Press()
	if sliding then
		return
	end
	local humanoid = getHumanoid()
	if humanoid and canSlide(humanoid) then
		slide(humanoid)
	else
		setCrouch(not crouching)
	end
end

function CrouchController.Start()
	CrouchPose.Start()
	-- Keyboard/gamepad only; phones use TouchButtonsController's round buttons.
	ContextActionService:BindAction(ACTION, function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			CrouchController.Press()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB)

	-- Show other players' slides too (the server stamps "SlideAt" when someone slides).
	local function watchSlides(other: Player)
		if other == player then
			return
		end
		other:GetAttributeChangedSignal("SlideAt"):Connect(function()
			SlidePose.Play(other.Character, Config.Slide.Seconds)
		end)
	end
	Players.PlayerAdded:Connect(watchSlides)
	for _, other in Players:GetPlayers() do
		watchSlides(other)
	end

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
