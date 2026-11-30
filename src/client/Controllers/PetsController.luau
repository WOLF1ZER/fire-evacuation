--!strict
-- Makes pets feel alive, on each client (smooth, and no network traffic):
--   * trapped pets in workspace.TrappedPets bob, wiggle and look around
--   * pets someone is carrying (player attribute "CarryingIds") follow behind that player
--     as small 3D models, hopping along in a little line

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PetModels = require(ReplicatedStorage.Shared.PetModels)

local FOLLOW_SCALE = 0.55
local ANIMATE_DISTANCE = 120 -- only animate trapped pets near the camera

local PetsController = {}

type Trapped = { rig: Model, base: CFrame, phase: number }
type Follower = { rig: Model, cf: CFrame }

local trapped: { [Model]: Trapped } = {}
local followers: { [Player]: { ids: string, pets: { Follower } } } = {}
local followFolder: Folder

local function track(pet: Instance)
	if not pet:IsA("Model") then
		return
	end
	local rig = pet:WaitForChild("Rig", 5)
	if rig and rig:IsA("Model") and pet.Parent then
		trapped[pet] = { rig = rig, base = rig:GetPivot(), phase = math.random() * math.pi * 2 }
	end
end

local function watchTrappedFolder(folder: Instance)
	folder.ChildAdded:Connect(function(child)
		task.spawn(track, child)
	end)
	folder.ChildRemoved:Connect(function(child)
		if child:IsA("Model") then
			trapped[child] = nil
		end
	end)
	for _, child in folder:GetChildren() do
		task.spawn(track, child)
	end
end

local function clearFollowers(player: Player)
	local entry = followers[player]
	if entry then
		for _, f in entry.pets do
			f.rig:Destroy()
		end
		followers[player] = nil
	end
end

local function refreshFollowers(player: Player)
	local ids = player:GetAttribute("CarryingIds")
	local text = if typeof(ids) == "string" then ids else ""
	local entry = followers[player]
	if entry and entry.ids == text then
		return
	end
	clearFollowers(player)
	if text == "" then
		return
	end
	local pets: { Follower } = {}
	local character = player.Character
	local start = if character then character:GetPivot() else CFrame.new()
	for _, id in string.split(text, ",") do
		local rig = PetModels.Build(id, FOLLOW_SCALE)
		rig.Name = `{player.Name}_{id}`
		rig:PivotTo(start)
		rig.Parent = followFolder
		table.insert(pets, { rig = rig, cf = start })
	end
	followers[player] = { ids = text, pets = pets }
end

local function watchPlayer(player: Player)
	player:GetAttributeChangedSignal("CarryingIds"):Connect(function()
		refreshFollowers(player)
	end)
	refreshFollowers(player)
end

function PetsController.Start()
	local f = Instance.new("Folder")
	f.Name = "FollowingPets"
	f.Parent = workspace
	followFolder = f

	local existing = workspace:FindFirstChild("TrappedPets")
	if existing then
		watchTrappedFolder(existing)
	end
	workspace.ChildAdded:Connect(function(child)
		if child.Name == "TrappedPets" then
			watchTrappedFolder(child)
		end
	end)

	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(clearFollowers)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end

	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		local camera = workspace.CurrentCamera
		local camPos = if camera then camera.CFrame.Position else Vector3.zero

		-- Trapped pets: hop + look around (only nearby ones, to keep it cheap)
		for pet, info in trapped do
			if pet.Parent == nil then
				trapped[pet] = nil
				continue
			end
			if (info.base.Position - camPos).Magnitude > ANIMATE_DISTANCE then
				continue
			end
			local p = t * 3 + info.phase
			local hop = math.abs(math.sin(p)) * 0.45
			local look = math.sin(t * 0.9 + info.phase) * 0.6
			local wiggle = math.sin(p * 2) * 0.08
			info.rig:PivotTo(info.base * CFrame.new(0, hop, 0) * CFrame.Angles(0, look, wiggle))
		end

		-- Followers: each pet chases a spot behind its carrier, in pairs
		for player, entry in followers do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) then
				continue
			end
			-- Ground level under this avatar (works for any avatar size).
			local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
			local ground = -((if humanoid then humanoid.HipHeight else 2) + root.Size.Y / 2)
			local alpha = 1 - math.exp(-8 * dt)
			for i, f in entry.pets do
				local row = math.floor((i - 1) / 2)
				local side = if i % 2 == 1 then -1.4 else 1.4
				local hop = math.abs(math.sin(t * 8 + i)) * 0.5
				local target = root.CFrame * CFrame.new(side, ground + 1.3 * FOLLOW_SCALE + hop, 3 + row * 2.2)
				local position = f.cf.Position:Lerp(target.Position, alpha)
				f.cf = CFrame.lookAt(position, position + root.CFrame.LookVector)
				f.rig:PivotTo(f.cf)
			end
		end
	end)
end

return PetsController
