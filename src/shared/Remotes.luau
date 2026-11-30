--!strict
-- One place that defines every RemoteEvent.
-- The server creates them; clients wait for them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local NAMES = {
	-- server -> client
	"PhaseChanged", -- (info: PhaseInfo)
	"FireNodesInit", -- (nodes: { FireNodeInit })
	"FireNodesChanged", -- (changes: { [number]: NodeState })
	"FireNodesClear", -- ()
	"SafetyTip", -- (text: string, positive: boolean)
	"Debrief", -- (payload: DebriefPayload)
	-- client -> server
	"SetCrouch", -- (crouching: boolean)
}

local folder: Folder
if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for _, name in NAMES do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

local function get(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

return {
	PhaseChanged = get("PhaseChanged"),
	FireNodesInit = get("FireNodesInit"),
	FireNodesChanged = get("FireNodesChanged"),
	FireNodesClear = get("FireNodesClear"),
	SafetyTip = get("SafetyTip"),
	Debrief = get("Debrief"),
	SetCrouch = get("SetCrouch"),
}
