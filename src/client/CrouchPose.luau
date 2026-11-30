--!strict
-- Crouch pose without an uploaded animation: drops the hips, bends the knees and leans
-- the back forward, blending in and out smoothly. Runs on every client for every player
-- whose server attribute "Crouching" is true (the local player uses its own state
-- immediately, so there is no delay). Works with R15 (hips + knees + waist), R6 (hips)
-- and custom rigs that use the same joint names; the hip drop follows the leg length.
--
-- How: after animations are applied (RunService.Stepped) we put our pose on top of the
-- animated Transform of each joint: Transform = rot0^-1 * pose * rot0 * animated, where
-- rot0 is the joint's C0 rotation, so the pose is written in the body's own axes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local SlidePose = require(script.Parent.SlidePose)

local CrouchPose = {}

type Joint = { motor: Motor6D, rot0: CFrame }
type Rig = {
	root: Joint?,
	waist: Joint?,
	hips: { Joint },
	knees: { Joint },
	drop: number,
}

local localCrouch = false
local weights: { [Model]: number } = {}
local rigs: { [Model]: Rig } = {}
-- Per joint: what we last wrote and the animation value under it. If a joint is not
-- animated, its Transform stays at what we wrote; we must not stack on top of that.
local lastWritten: { [Motor6D]: CFrame } = {}
local animated: { [Motor6D]: CFrame } = {}

local function joint(character: Model, ...: string): Joint?
	for _, name in { ... } do
		local m = character:FindFirstChild(name, true)
		if m and m:IsA("Motor6D") then
			return { motor = m, rot0 = m.C0.Rotation }
		end
	end
	return nil
end

local function partHeight(character: Model, name: string): number
	local p = character:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p.Size.Y else 0
end

local function buildRig(character: Model): Rig?
	local hips: { Joint } = {}
	local knees: { Joint } = {}
	for _, names in { { "LeftHip", "Left Hip" }, { "RightHip", "Right Hip" } } do
		local j = joint(character, table.unpack(names))
		if j then
			table.insert(hips, j)
		end
	end
	for _, name in { "LeftKnee", "RightKnee" } do
		local j = joint(character, name)
		if j then
			table.insert(knees, j)
		end
	end
	local root = joint(character, "Root", "RootJoint")
	if not root and #hips == 0 then
		return nil
	end
	-- Hip drop that keeps the feet on the floor with the bent knees (R15), or a deep
	-- squat for R6 (no knees). Scales with the avatar's leg length.
	local upper = partHeight(character, "LeftUpperLeg")
	local lower = partHeight(character, "LeftLowerLeg")
	local leg = upper + lower
	local drop = if #knees > 0 and leg > 0 then leg * Config.Crouch.DropFactor else Config.Crouch.DropR6
	return {
		root = root,
		waist = joint(character, "Waist"),
		hips = hips,
		knees = knees,
		drop = drop,
	}
end

local function apply(j: Joint, pose: CFrame)
	local motor = j.motor
	local current = motor.Transform
	local written = lastWritten[motor]
	if written and current == written then
		current = animated[motor] or CFrame.identity -- not animated: reuse the base
	else
		animated[motor] = current
	end
	local result = j.rot0:Inverse() * pose * j.rot0 * current
	motor.Transform = result
	lastWritten[motor] = result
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

function CrouchPose.Start()
	local C = Config.Crouch
	RunService.Stepped:Connect(function(_, dt)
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
			local rig = rigs[character]
			if not rig then
				local built = buildRig(character)
				if not built then
					continue
				end
				rigs[character] = built
				rig = built
				character.Destroying:Connect(function()
					rigs[character] = nil
					weights[character] = nil
				end)
			end
			local e = w * w * (3 - 2 * w) -- smoothstep
			-- Hips down + slight forward tilt (skip while sliding: the slide owns the hips)
			if rig.root and not SlidePose.IsActive(character) then
				apply(rig.root, CFrame.new(0, -rig.drop * e, 0) * CFrame.Angles(math.rad(-C.PelvisDegrees) * e, 0, 0))
			end
			if rig.waist then
				apply(rig.waist, CFrame.Angles(math.rad(-C.LeanDegrees) * e, 0, 0)) -- lean forward
			end
			local hipDeg = if #rig.knees > 0 then C.HipDegrees else C.HipDegreesR6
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
