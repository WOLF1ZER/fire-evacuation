--!strict
-- Sounds for things that happen in the world (all names are Config.Sounds slots):
--   * Caught        when you get caught
--   * DoorOpen/Close 3D, whenever any door's "Open" attribute changes
--   * Spray/Elevator 3D, from Remotes.Effect (sent by InteractionService)
--   * Purchase      when one of your upgrades goes up a level
--   * FireAmbience / Siren: optional loops on the fire core and the fire truck
-- (Rescue/Coins/Steam play in EffectsController, Slide/Crouch in CrouchController,
-- the alarm in AlarmController, wave rumbles in WaveVFXController.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Sounds = require(script.Parent.Parent.Sounds)

local player = Players.LocalPlayer

local SoundController = {}

local function watchDoors(maze: Instance)
	local quietUntil = os.clock() + 2 -- doors get their first state when the maze is built
	local doors = maze:WaitForChild("Doors", 10)
	if not doors then
		return
	end
	local function watch(door: Instance)
		if not door:IsA("Model") then
			return
		end
		door:GetAttributeChangedSignal("Open"):Connect(function()
			if os.clock() < quietUntil then
				return
			end
			local panel = door:FindFirstChild("Panel")
			local position = if panel and panel:IsA("BasePart") then panel.Position else door:GetPivot().Position
			Sounds.Play(if door:GetAttribute("Open") == true then "DoorOpen" else "DoorClose", position)
		end)
	end
	doors.ChildAdded:Connect(watch)
	for _, door in doors:GetChildren() do
		watch(door)
	end
end

-- Optional ambience loops (silent unless Config.Sounds has ids for them).
local function startLoops(maze: Instance)
	task.wait(1)
	local core = maze:FindFirstChild("FireCore", true)
	if core and core:IsA("BasePart") then
		Sounds.Loop("FireAmbience", core)
	end
	local truck = maze:FindFirstChild("FireTruck", true)
	if truck and truck:IsA("Model") then
		local part = truck:FindFirstChildWhichIsA("BasePart")
		if part then
			Sounds.Loop("Siren", part)
		end
	end
end

function SoundController.Start()
	player:GetAttributeChangedSignal("KnockedOut"):Connect(function()
		if player:GetAttribute("KnockedOut") == true then
			Sounds.Play("Caught")
		end
	end)

	Remotes.Effect.OnClientEvent:Connect(function(kind: string, position: Vector3)
		if typeof(position) ~= "Vector3" then
			return
		end
		if kind == "Spray" then
			Sounds.Play("Spray", position)
		elseif kind == "Elevator" then
			Sounds.Play("Elevator", position)
		end
	end)

	-- Upgrade bought: a level went up in the profile snapshot.
	local levels: { [string]: number }? = nil
	Remotes.ProfileChanged.OnClientEvent:Connect(function(snapshot: Types.ProfileSnapshot)
		if levels then
			for id, level in snapshot.upgrades do
				if level > (levels[id] or 0) then
					Sounds.Play("Purchase")
					break
				end
			end
		end
		levels = table.clone(snapshot.upgrades)
	end)

	local function onMaze(child: Instance)
		if child.Name == "Maze" then
			task.spawn(watchDoors, child)
			task.spawn(startLoops, child)
		end
	end
	workspace.ChildAdded:Connect(onMaze)
	local existing = workspace:FindFirstChild("Maze")
	if existing then
		onMaze(existing)
	end
end

return SoundController
