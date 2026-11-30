--!strict
-- Client entry point.

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Controllers = script.Parent:WaitForChild("Controllers")
-- Controllers build their UI here; waiting first means none of them yield in Start()
-- before connecting to the remotes.
Players.LocalPlayer:WaitForChild("PlayerGui")

local ORDER = {
	"HUDController",
	"WaveVFXController",
	"AlarmController",
	"CrouchController",
	"MenuController",
	"HotbarController",
	"EffectsController",
	"PetsController",
	"MinimapController",
	"SprintController",
	"SoundController",
	"LeaderboardController",
	"TouchButtonsController",
}

for _, name in ORDER do
	local module = Controllers:WaitForChild(name) :: ModuleScript
	local controller = (require :: any)(module)
	if controller.Start then
		task.spawn(controller.Start)
	end
end

-- Every controller is listening now. A queued remote event only reaches the FIRST
-- listener, so ask the server to send the current wave + profile again.
Remotes.RequestSync:FireServer()
