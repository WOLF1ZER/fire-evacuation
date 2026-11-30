--!strict
-- Crouch pose without an uploaded animation: drops the hips, bends the knees and leans
-- the back forward, blending in and out smoothly. Runs on every client for every player
-- whose server attribute "Crouching" is true (the local player uses its own state
-- immediately). Works with classic Motor6D rigs and Roblox's newer AnimationConstraint
-- joints (see Joints.luau), R15 (hips + knees + waist) and R6 (hips only).
--
-- Runs in RunService.Stepped, after animations have been applied, and stacks the pose on
-- top of the animated Transform (so crouch-walking still moves the legs).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Joints = require(script.Parent.Joints)
local SlidePose = require(script.Parent.SlidePose)

local CrouchPose = {}

local localCrouch = false
local weights: { [Model]: number } = {}
local rigs: { [Model]: Joints.Rig } = {}
-- Per joint: what we last wrote and the animation value under it. A joint that no
-- animation touches keeps what we wrote; we must not stack on top of that again.
local lastWritten: { [Instance]: CFrame } = {}
local animated: { [Instance]: CFrame } = {}
local warned: { [Model]: boolean } = {}

local function apply(joint: Joints.Joint, pose: CFrame)
	local key = joint.instance
	local current = Joints.GetTransform(joint)
	local written = lastWritten[key]
	if written and current == written then
		current = animated[key] or CFrame.identity
	else
		animated[key] = current
	end
	local result = Joints.Local(joint, pose) * current
	Joints.SetTransform(joint, result)
	lastWritten[key] = result
end

local function wantsCrouch(player: Player): boolean
	if player:GetAttribute("KnockedOut") == true then
		return false
	end
	if player == Players.LocalPlayer then
		return localCrouch
	end
	return player:GetAttribute("Crouching") == true
end

function CrouchPose.SetLocal(crouching: boolean)
	localCrouch = crouching
end

local function getRig(character: Model): Joints.Rig?
	local rig = rigs[character]
	if rig then
		return rig
	end
	local found = Joints.Find(character)
	if not found and not warned[character] then
		warned[character] = true
		warn(`[CrouchPose] No body joints found on {character.Name}'s avatar; crouch pose skipped.`)
	end
	if found then
		rigs[character] = found
		character.Destroying:Connect(function()
			rigs[character] = nil
			weights[character] = nil
		end)
	end
	return found
end

function CrouchPose.Start()
	local C = Config.Crouch
	RunService.Stepped:Connect(function(_, dt: number)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if not character then
				continue
			end
			local target = if wantsCrouch(player) then 1 else 0
			local w = weights[character] or 0
			w += math.clamp(target - w, -C.BlendSpeed * dt, C.BlendSpeed * dt)
			weights[character] = w
			if w <= 0.001 then
				continue
			end
			local rig = getRig(character)
			if not rig then
				continue
			end
			local e = w * w * (3 - 2 * w) -- smoothstep
			local hasKnees = #rig.knees > 0
			local drop = if hasKnees and rig.legLength > 0 then rig.legLength * C.DropFactor else C.DropR6
			-- Hips down + slight forward tilt (skip while sliding: the slide owns the hips)
			if rig.root and not SlidePose.IsActive(character) then
				apply(rig.root, CFrame.new(0, -drop * e, 0) * CFrame.Angles(math.rad(-C.PelvisDegrees) * e, 0, 0))
			end
			if rig.waist then
				apply(rig.waist, CFrame.Angles(math.rad(-C.LeanDegrees) * e, 0, 0)) -- lean forward
			end
			local hipDeg = if hasKnees then C.HipDegrees else C.HipDegreesR6
			for _, hip in rig.hips do
				apply(hip, CFrame.Angles(math.rad(hipDeg) * e, 0, 0)) -- thighs come forward
			end
			for _, knee in rig.knees do
				apply(knee, CFrame.Angles(math.rad(-C.KneeDegrees) * e, 0, 0)) -- shins fold back
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if player.Character then
			rigs[player.Character] = nil
			weights[player.Character] = nil
		end
	end)
end

return CrouchPose
