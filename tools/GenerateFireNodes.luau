--[[
	GenerateFireNodes — run in Roblox Studio's Command Bar (View > Command Bar).

	Placing hundreds of fire nodes by hand is painful, so:
	  1. Inside your map, draw big transparent "volume" Parts that cover each room and corridor
	     (floor to ceiling). Don't put them in Geometry, anywhere else in the map is fine.
	  2. Select those volume Parts.
	  3. Paste this whole file into the Command Bar and press Enter.

	Nodes are created in <Map>/FireNodes/<VolumeName>/ on a grid, at HEIGHT studs above the
	bottom of each volume. Delete the volume Parts afterwards (or keep them for re-generating).
	Ctrl+Z undoes the whole generation.

	Tips:
	  * Give volumes clear names ("Kitchen", "Corridor2F"); that's what the node folders are called.
	  * Set a "Flammability" number attribute on a volume (e.g. 2 for a paper storage room,
	    0.3 for a concrete stairwell) and every node inside copies it.
]]

local SPACING = 5 -- studs between nodes (keep below Config.NodeLinkDistance = 8)
local HEIGHT = 5 -- studs above the bottom of the volume (about head height)

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Selection = game:GetService("Selection")

local recording = ChangeHistoryService:TryBeginRecording("GenerateFireNodes")

local function findMap(instance)
	local current = instance.Parent
	while current and current ~= game do
		if current:IsA("Model") and current:FindFirstChild("FireNodes") then
			return current
		end
		current = current.Parent
	end
	return nil
end

local created = 0
for _, volume in Selection:Get() do
	if not volume:IsA("BasePart") then
		continue
	end
	local map = findMap(volume)
	if not map then
		warn(`"{volume.Name}" is not inside a map Model that has a FireNodes folder. Skipped.`)
		continue
	end

	local roomFolder = map.FireNodes:FindFirstChild(volume.Name)
	if roomFolder then
		roomFolder:ClearAllChildren()
	else
		roomFolder = Instance.new("Folder")
		roomFolder.Name = volume.Name
		roomFolder.Parent = map.FireNodes
	end

	local size = volume.Size
	local nx = math.max(1, math.floor(size.X / SPACING))
	local nz = math.max(1, math.floor(size.Z / SPACING))
	local y = -size.Y / 2 + math.min(HEIGHT, size.Y - 0.5)
	local flammability = volume:GetAttribute("Flammability")

	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local x = -size.X / 2 + (i + 0.5) * size.X / nx
			local z = -size.Z / 2 + (j + 0.5) * size.Z / nz
			local node = Instance.new("Part")
			node.Name = "Node"
			node.Size = Vector3.new(1, 1, 1)
			node.Shape = Enum.PartType.Ball
			node.Material = Enum.Material.Neon
			node.Color = Color3.fromRGB(255, 120, 30)
			node.Transparency = 0.4 -- visible while editing; the game hides them
			node.Anchored = true
			node.CanCollide = false
			node.CanTouch = false
			node.CanQuery = false
			node.CFrame = volume.CFrame * CFrame.new(x, y, z)
			if typeof(flammability) == "number" then
				node:SetAttribute("Flammability", flammability)
			end
			node.Parent = roomFolder
			created += 1
		end
	end
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print(`[GenerateFireNodes] Created {created} nodes.`)
