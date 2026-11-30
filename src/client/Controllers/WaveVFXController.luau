--!strict
-- Draws the moving fire/smoke wave. The server sends start time + speed once;
-- every client animates it locally, so there is no per-frame network traffic.
-- Smoke waves float above the floor: the gap is where crouching players breathe.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Sounds = require(script.Parent.Parent.Sounds)
local WaveTypes = require(ReplicatedStorage.Shared.WaveTypes)

local player = Players.LocalPlayer
local WAVE_HEIGHT = Config.Maze.WallHeight -- fills the corridor up to the ceiling

local WaveVFXController = {}

local body: Part? = nil
local conn: RBXScriptConnection? = nil
local sound: Sound? = nil

local SHAKE = "WaveShake"
local shaking = false

local function stop()
	if shaking then
		RunService:UnbindFromRenderStep(SHAKE)
		shaking = false
	end
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if body then
		body:Destroy()
		body = nil
	end
	if sound then
		sound:Destroy()
		sound = nil
	end
end

local function makeBody(element: Types.Element): Part
	local p = Instance.new("Part")
	p.Name = "Wave"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false

	local emitter = Instance.new("ParticleEmitter")
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-30, 30)

	if element == "Fire" then
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(255, 110, 30)
		p.Transparency = 0.45
		emitter.Texture = "rbxasset://textures/particles/fire_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 60, 20))
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5), NumberSequenceKeypoint.new(1, 1) })
		emitter.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		emitter.Lifetime = NumberRange.new(0.6, 1.2)
		emitter.Speed = NumberRange.new(4, 9)
		emitter.Acceleration = Vector3.new(0, 12, 0)
		emitter.Rate = 260
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 140, 50)
		light.Range = 40
		light.Brightness = 3
		light.Parent = p
		local embers = Instance.new("ParticleEmitter")
		embers.Shape = Enum.ParticleEmitterShape.Box
		embers.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		embers.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 90, 30))
		embers.LightEmission = 1
		embers.Size = NumberSequence.new(0.6, 0)
		embers.Lifetime = NumberRange.new(1, 2)
		embers.Speed = NumberRange.new(6, 14)
		embers.SpreadAngle = Vector2.new(40, 40)
		embers.EmissionDirection = Enum.NormalId.Top
		embers.Acceleration = Vector3.new(0, 4, -6)
		embers.Rate = 120
		embers.Parent = p
	else
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(70, 70, 75)
		p.Transparency = 0.3
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromRGB(60, 60, 60))
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 12) })
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(0.4, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Lifetime = NumberRange.new(2, 3)
		emitter.Speed = NumberRange.new(0.5, 2)
		emitter.Rate = 120
	end
	emitter.Parent = p
	p.Parent = workspace
	return p
end

local function start(state: Types.WaveState)
	stop()
	local wave = state.waveId and WaveTypes[state.waveId]
	local startTime, startZ, speed, thickness = state.startTime, state.startZ, state.speed, state.thickness
	local xMin, xMax = state.xMin, state.xMax
	if not (wave and startTime and startZ and speed and thickness and xMin and xMax) then
		return
	end

	local isSmoke = wave.element == "Smoke"
	local bottom = if isSmoke then Config.Smoke.ClearAirHeight else 0
	local height = WAVE_HEIGHT - bottom
	local width = xMax - xMin + 4
	local centerX = (xMin + xMax) / 2
	local p = makeBody(wave.element)
	body = p

	-- Rumble that gets louder as the front comes closer (volume set every frame below).
	local soundName = if isSmoke then "SmokeWave" else "FireWave"
	local fullVolume = Sounds.Volume(soundName)
	sound = Sounds.Loop(soundName)
	if sound then
		sound.Volume = 0
	end

	-- Camera shake that grows as the wave front gets close (fire shakes harder).
	local strength = if isSmoke then 0.15 else 0.6
	local camera = workspace.CurrentCamera
	shaking = true
	RunService:BindToRenderStep(SHAKE, Enum.RenderPriority.Camera.Value + 1, function()
		local front = startZ - speed * (workspace:GetServerTimeNow() - startTime)
		local distance = math.abs(camera.CFrame.Position.Z - front)
		local amount = strength * math.clamp(1 - distance / 70, 0, 1)
		if amount > 0.01 then
			local t = os.clock() * 30
			camera.CFrame *= CFrame.Angles(
				math.rad(math.noise(t, 0) * amount * 2),
				math.rad(math.noise(0, t) * amount * 2),
				0
			)
		end
	end)

	conn = RunService.RenderStepped:Connect(function()
		local front = startZ - speed * (workspace:GetServerTimeNow() - startTime)
		local bandMin, bandMax = math.max(front, 0), front + thickness
		if bandMax <= 0 then
			stop()
			return
		end
		local length = math.max(bandMax - bandMin, 0.1)
		p.Size = Vector3.new(width, height, length)
		p.CFrame = CFrame.new(centerX, bottom + height / 2, (bandMin + bandMax) / 2)
		local s = sound
		if s then
			-- Loud when you're in it or it's right in front of you, quiet far away.
			local myZ = camera.CFrame.Position.Z
			local distance = if myZ >= front and myZ <= front + thickness
				then 0
				else math.min(math.abs(myZ - front), math.abs(myZ - (front + thickness)))
			s.Volume = fullVolume * math.clamp(1 - distance / 160, 0.08, 1)
		end
	end)
end

function WaveVFXController.Start()
	-- Screen tint when you are inside the smoke.
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "SmokeTint"
	tint.Enabled = false
	tint.Saturation = -0.6
	tint.Brightness = -0.12
	tint.TintColor = Color3.fromRGB(200, 200, 200)
	tint.Parent = Lighting
	local blur = Instance.new("BlurEffect")
	blur.Name = "SmokeBlur"
	blur.Size = 6
	blur.Enabled = false
	blur.Parent = Lighting
	player:GetAttributeChangedSignal("InSmoke"):Connect(function()
		local on = player:GetAttribute("InSmoke") == true
		tint.Enabled = on
		-- Crouching = clear view, standing = blurry. Visual hint to crouch.
		blur.Enabled = on and player:GetAttribute("Crouching") ~= true
	end)
	player:GetAttributeChangedSignal("Crouching"):Connect(function()
		blur.Enabled = player:GetAttribute("InSmoke") == true and player:GetAttribute("Crouching") ~= true
	end)

	Remotes.WaveState.OnClientEvent:Connect(function(state: Types.WaveState)
		if state.phase == "Wave" then
			start(state)
		elseif state.phase ~= "Warning" then
			stop()
		end
	end)
end

return WaveVFXController
