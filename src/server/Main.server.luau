--!strict
-- Server entry point: loads every service, runs Init() on all of them, then Start().

local Services = script.Parent:WaitForChild("Services")

-- Order matters: a service may only use services listed before it during Init().
local ORDER = {
	"DataService",
	"SafetyEventService",
	"MapService",
	"FireService",
	"HazardService",
	"InteractionService",
	"ScoringService",
	"RoundService",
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

print("[Server] Fire Evacuation started")
