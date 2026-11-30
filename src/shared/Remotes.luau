--!strict
-- Every RemoteEvent in one place. The server creates them; clients wait for them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local NAMES = {
	-- server -> client
	"WaveState", -- (state: WaveState)
	"SafetyTip", -- (text: string, positive: boolean)
	"Notice", -- (text: string) big centre-screen announcement
	"ProfileChanged", -- (snapshot: ProfileSnapshot)
	"Effect", -- (kind: string, position: Vector3, color: Color3?, text: string?) one-shot visual effect
	-- client -> server
	"SetCrouch", -- (crouching: boolean)
	"SetSprint", -- (sprinting: boolean)
	"Slide", -- () started a slide (costs stamina, shows the slide pose to everyone)
	"BuyUpgrade", -- (id: UpgradeId)
	"RequestSync", -- () client is ready: resend wave state + profile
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
	WaveState = get("WaveState"),
	SafetyTip = get("SafetyTip"),
	Notice = get("Notice"),
	ProfileChanged = get("ProfileChanged"),
	Effect = get("Effect"),
	SetCrouch = get("SetCrouch"),
	SetSprint = get("SetSprint"),
	Slide = get("Slide"),
	BuyUpgrade = get("BuyUpgrade"),
	RequestSync = get("RequestSync"),
}
