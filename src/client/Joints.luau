--!strict
-- Finds the body joints we pose (crouch, slide) on any avatar, for BOTH joint systems:
--   * classic Motor6D joints (C0 / C1 / Transform)
--   * Roblox's newer avatar joints (AnimationConstraint with Attachment0/1 + Transform),
--     which replace Motor6D when Workspace.AvatarJointUpgrade is on.
-- Joints are recognised by the body part they move (LowerTorso, LeftUpperLeg, ...),
-- not by name, so renamed joints still work.
--
-- Posing: Transform = rot0^-1 * pose * rot0 * (animated transform), where rot0 is the
-- joint frame's rotation on the parent part. `pose` is then written in the parent
-- part's own axes (X right, Y up, -Z forward): +X rotation tilts backward.

local Joints = {}

export type Joint = {
	instance: Motor6D | AnimationConstraint,
	rot0: CFrame,
}

export type Rig = {
	root: Joint?, -- body to HumanoidRootPart (hips height + whole-body lean)
	waist: Joint?, -- upper body (R15)
	hips: { Joint },
	knees: { Joint },
	legLength: number, -- upper + lower leg (R15), 0 if unknown
}

-- Part a joint moves, and the joint frame's rotation on the parent part.
local function describe(instance: Instance): (string?, CFrame?)
	if instance:IsA("Motor6D") then
		local part1 = instance.Part1
		return if part1 then part1.Name else nil, instance.C0.Rotation
	elseif instance:IsA("AnimationConstraint") then
		local a0, a1 = instance.Attachment0, instance.Attachment1
		if a0 and a1 and a1.Parent then
			return a1.Parent.Name, a0.CFrame.Rotation
		end
	end
	return nil, nil
end

local ROOT_PARTS = { LowerTorso = true, Torso = true }
local HIP_PARTS = { LeftUpperLeg = true, RightUpperLeg = true, ["Left Leg"] = true, ["Right Leg"] = true }
local KNEE_PARTS = { LeftLowerLeg = true, RightLowerLeg = true }

function Joints.Find(character: Model): Rig?
	local rig: Rig = { hips = {}, knees = {}, legLength = 0 }
	for _, d in character:GetDescendants() do
		if not (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
			continue
		end
		local partName, rot0 = describe(d)
		if not (partName and rot0) then
			continue
		end
		local joint: Joint = { instance = d :: any, rot0 = rot0 }
		if ROOT_PARTS[partName] and not rig.root then
			rig.root = joint
		elseif partName == "UpperTorso" then
			rig.waist = joint
		elseif HIP_PARTS[partName] then
			table.insert(rig.hips, joint)
		elseif KNEE_PARTS[partName] then
			table.insert(rig.knees, joint)
		end
	end
	if not rig.root and #rig.hips == 0 then
		return nil
	end
	local upper = character:FindFirstChild("LeftUpperLeg")
	local lower = character:FindFirstChild("LeftLowerLeg")
	if upper and upper:IsA("BasePart") and lower and lower:IsA("BasePart") then
		rig.legLength = upper.Size.Y + lower.Size.Y
	end
	return rig
end

function Joints.GetTransform(joint: Joint): CFrame
	return (joint.instance :: any).Transform
end

function Joints.SetTransform(joint: Joint, value: CFrame)
	(joint.instance :: any).Transform = value
end

-- Turns a pose written in the parent part's axes into this joint's Transform space.
function Joints.Local(joint: Joint, pose: CFrame): CFrame
	return joint.rot0:Inverse() * pose * joint.rot0
end

return Joints
