--!strict
-- Plays the sounds defined in Config.Sounds, by name.
--   Sounds.Play("Click")                  -- flat (menus, your own actions)
--   Sounds.Play("DoorOpen", position)      -- 3D: heard from that spot, quieter far away
--   local loop = Sounds.Loop("FireWave")   -- looping; set loop.Volume, call loop:Destroy()
-- Empty ids are silent, so missing sounds never break anything.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)

local Sounds = {}

local folder: Folder? = nil

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "LocalSounds"
	f.Parent = workspace
	folder = f
	return f
end

local function make(name: string): Sound?
	local def = Config.Sounds[name]
	if not def or def.id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = def.id
	s.Volume = def.volume or 0.5
	s.PlaybackSpeed = def.speed or 1
	return s
end

-- Base volume from Config (for loops whose volume you scale yourself).
function Sounds.Volume(name: string): number
	local def = Config.Sounds[name]
	return if def then def.volume or 0.5 else 0
end

function Sounds.Play(name: string, position: Vector3?)
	local s = make(name)
	if not s then
		return
	end
	if position then
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.one * 0.2
		p.CFrame = CFrame.new(position)
		p.Parent = getFolder()
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 10
		s.RollOffMaxDistance = 140
		s.Parent = p
		Debris:AddItem(p, 6)
	else
		s.Parent = SoundService
		Debris:AddItem(s, 6)
	end
	s:Play()
end

-- A looping sound, flat (no parent) or attached to a part/attachment (3D).
function Sounds.Loop(name: string, parent: Instance?): Sound?
	local s = make(name)
	if not s then
		return nil
	end
	s.Looped = true
	if parent then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 15
		s.RollOffMaxDistance = 200
	end
	s.Parent = parent or SoundService
	s:Play()
	return s
end

return Sounds
