--!strict
-- One-shot visual effects the server asks for (Remotes.Effect), plus ambient effects:
--   Rescue  -> sparkle burst + the pet's emoji floating up
--   Deposit -> confetti + "+123 💰" floating up
--   Steam   -> white puff where a small fire was put out
-- and flickering lamps deep in the building (tagged "FlickerLight" by the server).
-- Effects run on each client, so the server sends one message instead of many parts.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UI = require(script.Parent.Parent.UI)

local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local HEAR_DISTANCE = 60

local EffectsController = {}

local folder: Folder

-- An invisible anchored part to hang emitters / billboards on; cleaned up automatically.
local function anchor(position: Vector3, lifetime: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.CFrame = CFrame.new(position)
	p.Parent = folder
	Debris:AddItem(p, lifetime)
	return p
end

type BurstOptions = {
	count: number,
	color: ColorSequence,
	texture: string,
	size: NumberSequence,
	speed: NumberRange,
	lifetime: NumberRange,
	spread: number?,
	acceleration: Vector3?,
	light: number?,
	rotation: boolean?,
}

local function burst(position: Vector3, o: BurstOptions)
	local p = anchor(position, 4)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = o.texture
	e.Color = o.color
	e.Size = o.size
	e.Speed = o.speed
	e.Lifetime = o.lifetime
	e.SpreadAngle = Vector2.one * (o.spread or 180)
	e.Acceleration = o.acceleration or Vector3.zero
	e.LightEmission = o.light or 0
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.7, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	if o.rotation then
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-200, 200)
	end
	e.Parent = p
	e:Emit(o.count)
end

-- Text that rises and fades above a point in the world.
local function floatText(position: Vector3, text: string, color: Color3)
	local p = anchor(position, 2)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 60)
	gui.StudsOffset = Vector3.new(0, 2, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = UI.Font
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	gui.Parent = p
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffset = Vector3.new(0, 7, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
end

local function near(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < HEAR_DISTANCE
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 210, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 220, 120)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 100, 255)),
})

local handlers: { [string]: (position: Vector3, color: Color3?, text: string?) -> () } = {
	Rescue = function(position, color, text)
		local c = color or UI.Gold
		burst(position, {
			count = 40,
			color = ColorSequence.new(UI.Lighten(c, 0.4), c),
			texture = SPARKLES,
			size = NumberSequence.new(1.2, 0),
			speed = NumberRange.new(8, 16),
			lifetime = NumberRange.new(0.6, 1.1),
			light = 1,
		})
		floatText(position, `💖 {text or "🐾"}`, UI.Lighten(c, 0.3))
		if near(position) then
			UI.PlaySound(Config.Sounds.Reward, 0.5)
		end
	end,
	Deposit = function(position, color, text)
		burst(position + Vector3.new(0, 2, 0), {
			count = 70,
			color = RAINBOW,
			texture = SPARKLES,
			size = NumberSequence.new(0.9, 0.3),
			speed = NumberRange.new(18, 28),
			lifetime = NumberRange.new(1.2, 2),
			spread = 45,
			acceleration = Vector3.new(0, -30, 0),
			light = 0.6,
			rotation = true,
		})
		floatText(position + Vector3.new(0, 2, 0), text or "+💰", color or UI.Gold)
		if near(position) then
			UI.PlaySound(Config.Sounds.Reward, 0.6)
		end
	end,
	Steam = function(position)
		burst(position + Vector3.new(0, 1, 0), {
			count = 30,
			color = ColorSequence.new(Color3.fromRGB(240, 240, 245)),
			texture = SMOKE,
			size = NumberSequence.new(2, 9),
			speed = NumberRange.new(4, 9),
			lifetime = NumberRange.new(1, 1.8),
			spread = 50,
			acceleration = Vector3.new(0, 6, 0),
		})
		floatText(position, "✅ Fire out!", UI.Good)
	end,
}

-- Lamps near the fire flicker (cheap: one loop for all of them).
local function startFlicker()
	local lamps: { [BasePart]: true } = {}
	local function add(instance: Instance)
		if instance:IsA("BasePart") then
			lamps[instance] = true
		end
	end
	CollectionService:GetInstanceAddedSignal("FlickerLight"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("FlickerLight"):Connect(function(instance)
		if instance:IsA("BasePart") then
			lamps[instance] = nil
		end
	end)
	for _, instance in CollectionService:GetTagged("FlickerLight") do
		add(instance)
	end
	task.spawn(function()
		while true do
			task.wait(0.08)
			for lamp in lamps do
				local light = lamp:FindFirstChildOfClass("PointLight")
				local off = math.random() < 0.12
				lamp.Transparency = if off then 0.7 else 0
				if light then
					light.Brightness = if off then 0.1 else 0.9 + math.random() * 0.6
				end
			end
		end
	end)
end

function EffectsController.Start()
	local f = Instance.new("Folder")
	f.Name = "LocalEffects"
	f.Parent = workspace
	folder = f

	Remotes.Effect.OnClientEvent:Connect(function(kind: string, position: Vector3, color: Color3?, text: string?)
		local handler = handlers[kind]
		if handler and typeof(position) == "Vector3" then
			handler(position, color, text)
		end
	end)
	startFlicker()
end

return EffectsController
