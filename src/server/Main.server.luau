--!strict
-- Server entry point: loads every service, runs Init() on all of them, then Start().

local Players = game:GetService("Players")

local EmergencyNumbers = require(script.Parent.EmergencyNumbers)

local Services = script.Parent:WaitForChild("Services")

-- Order matters: a service may only use services listed before it during Init().
local ORDER = {
	"DataService",
	"SafetyEventService",
	"MazeService",
	"HazardService",
	"PetService",
	"InteractionService",
	"UpgradeService",
	"WaveService",
}

local loaded: { any } = {}
for _, name in ORDER do
	local module = Services:WaitForChild(name) :: ModuleScript
	table.insert(loaded, (require :: any)(module))
end

for _, service in loaded do
	if service.Init then
		service.Init()
	end
end
for _, service in loaded do
	if service.Start then
		service.Start()
	end
end

-- The real-life emergency number for each player's country (shown in the Safety Cards menu).
local function onPlayer(player: Player)
	player:SetAttribute("EmergencyNumber", EmergencyNumbers.ForPlayer(player))
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

print("[Server] Fire Rescue Maze started")
