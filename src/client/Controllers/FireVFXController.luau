--!strict
-- Draws fire and smoke for every fire node. The server only sends node states;
-- all effects live on this client, and far-away effects are switched off for performance.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local NodeState = Types.NodeState

type Anchor = {
	part: BasePart,
	state: number,
	fire: Fire?,
	smoke: ParticleEmitter?,
	light: PointLight?,
	visible: boolean,
}

local FireVFXController = {}

local folder: Folder? = nil
local anchors: { [number]: Anchor } = {}

local atmosphere: Atmosphere? = nil
local baseDensity = 0.3
local baseHaze = 0

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "FireVFX"
	f.Parent = workspace
	folder = f
	return f
end

local function clearAll()
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(anchors)
end

local function makeSmoke(parent: BasePart, dark: boolean): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	local shade = if dark then 45 else 85
	e.Color = ColorSequence.new(Color3.fromRGB(shade, shade, shade))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9) })
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.3, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(3, 5)
	e.Rate = 5
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 0.6, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-15, 15)
	e.Parent = parent
	return e
end

local function applyVisuals(anchor: Anchor)
	local on = anchor.visible
	local state = anchor.state
	local burning = state == NodeState.Burning
	local smoky = state == NodeState.Smoke or state == NodeState.BurntOut or burning

	if burning and not anchor.fire then
		local fire = Instance.new("Fire")
		fire.Size = 7
		fire.Heat = 10
		fire.Parent = anchor.part
		anchor.fire = fire
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 140, 50)
		light.Range = 14
		light.Brightness = 2
		light.Shadows = false
		light.Parent = anchor.part
		anchor.light = light
	end
	if smoky and not anchor.smoke then
		anchor.smoke = makeSmoke(anchor.part, state == NodeState.BurntOut)
	end

	if anchor.fire then
		anchor.fire.Enabled = on and burning
	end
	if anchor.light then
		anchor.light.Enabled = on and burning
	end
	if anchor.smoke then
		anchor.smoke.Enabled = on and smoky
		anchor.smoke.Rate = if burning then 7 else 4
	end
end

local function onInit(nodes: { Types.FireNodeInit })
	clearAll()
	local parent = getFolder()
	for _, n in nodes do
		local part = Instance.new("Part")
		part.Name = tostring(n.id)
		part.Size = Vector3.new(1, 1, 1)
		part.Position = n.position
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Transparency = 1
		part.Parent = parent
		anchors[n.id] = { part = part, state = NodeState.Clear, visible = false }
	end
end

local function onChanged(changes: { number })
	for i = 1, #changes, 2 do
		local anchor = anchors[changes[i]]
		if anchor then
			anchor.state = changes[i + 1]
			applyVisuals(anchor)
		end
	end
end

local function ensureAtmosphere(): Atmosphere
	if atmosphere then
		return atmosphere
	end
	local existing = Lighting:FindFirstChildOfClass("Atmosphere")
	local a: Atmosphere
	if existing then
		a = existing
	else
		a = Instance.new("Atmosphere")
		a.Density = 0.3
		a.Parent = Lighting
	end
	baseDensity = a.Density
	baseHaze = a.Haze
	atmosphere = a
	return a
end

function FireVFXController.Start()
	Remotes.FireNodesInit.OnClientEvent:Connect(onInit)
	Remotes.FireNodesChanged.OnClientEvent:Connect(onChanged)
	Remotes.FireNodesClear.OnClientEvent:Connect(clearAll)

	local atmos = ensureAtmosphere()
	local camera = workspace.CurrentCamera

	-- Flickering firelight, only for visible fires.
	RunService.RenderStepped:Connect(function()
		for _, anchor in anchors do
			local light = anchor.light
			if light and light.Enabled then
				light.Brightness = 1.6 + math.random() * 0.8
			end
		end
	end)

	-- Distance culling + "thick smoke" fog around the camera.
	while true do
		task.wait(0.5)
		local camPos = camera.CFrame.Position
		local near, smoky = 0, 0
		for _, anchor in anchors do
			local dist = (anchor.part.Position - camPos).Magnitude
			local visible = dist <= Config.VFXRenderDistance
			if visible ~= anchor.visible then
				anchor.visible = visible
				applyVisuals(anchor)
			end
			if dist <= Config.SmokeFogRadius then
				near += 1
				if anchor.state ~= NodeState.Clear then
					smoky += 1
				end
			end
		end
		local fraction = if near > 0 then smoky / near else 0
		TweenService:Create(atmos, TweenInfo.new(0.5), {
			Density = baseDensity + (0.62 - baseDensity) * fraction,
			Haze = baseHaze + 4 * fraction,
		}):Play()
	end
end

return FireVFXController
