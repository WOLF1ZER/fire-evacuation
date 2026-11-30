--!strict
-- The slide pose: leans the whole body back and drops the hips, like sliding into base.
-- Works on most avatars (R6, R15 and custom rigs) without an uploaded animation:
-- we find the Motor6D that connects the body to the HumanoidRootPart and override its
-- Transform every frame in RunService.Stepped (which runs after animations are applied).
-- CrouchPose asks IsActive() so it leaves the hips to us while a slide plays.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local SlidePose = {}

local active: { [Model]: number } = {} -- character -> token, so a new slide replaces the old one
local nextToken = 0

local function rootMotor(character: Model): Motor6D?
	for _, d in character:GetDescendants() do
		if d:IsA("Motor6D") then
			local part0 = d.Part0
			if part0 and part0.Name == "HumanoidRootPart" then
				return d
			end
		end
	end
	return nil
end

function SlidePose.IsActive(character: Model): boolean
	return active[character] ~= nil
end

function SlidePose.Play(character: Model?, seconds: number)
	if not character then
		return
	end
	local motor = rootMotor(character)
	if not motor then
		return
	end
	nextToken += 1
	local token = nextToken
	active[character] = token
	local lean = math.rad(Config.Slide.LeanDegrees)
	local drop = Config.Slide.Drop
	-- Rotate around the joint itself, using the root part's axes: T = rot0^-1 * pose * rot0
	local rot0 = motor.C0.Rotation
	local started = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Stepped:Connect(function()
		local alpha = (os.clock() - started) / seconds
		if alpha >= 1 or active[character] ~= token or motor.Parent == nil then
			conn:Disconnect()
			if active[character] == token then
				active[character] = nil
			end
			return
		end
		-- Ease in fast, hold, ease out at the end.
		local k = math.min(1, alpha * 6) * math.min(1, (1 - alpha) * 5)
		local pose = CFrame.new(0, -drop * k, 0) * CFrame.Angles(lean * k, 0, 0) -- +X = lean back
		-- Set (not multiply): if no animation resets this joint every frame, multiplying
		-- would keep adding up and spin the body.
		motor.Transform = rot0:Inverse() * pose * rot0
	end)
end

return SlidePose
