--!strict
-- Client entry point.

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Controllers = script.Parent:WaitForChild("Controllers")

local ORDER = {
	"HUDController",
	"FireVFXController",
	"AlarmController",
	"CrouchController",
	"DebriefController",
}

for _, name in ORDER do
	local module = Controllers:WaitForChild(name) :: ModuleScript
	local controller = (require :: any)(module)
	if controller.Start then
		task.spawn(controller.Start)
	end
end
