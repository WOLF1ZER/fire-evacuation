--!strict
-- Per-player session state (not saved). Services read and write it through these helpers.

local Players = game:GetService("Players")

export type State = {
	knocked: boolean, -- caught by fire/smoke, waiting to respawn at the station
	frozenUntil: number, -- os.clock(); stuck in an elevator etc.
	carrying: { string }, -- pet ids being carried right now
}

local PlayerState = {}

local states: { [Player]: State } = {}

function PlayerState.Get(player: Player): State
	local s = states[player]
	if not s then
		s = { knocked = false, frozenUntil = 0, carrying = {} }
		states[player] = s
	end
	return s
end

function PlayerState.IsFrozen(player: Player): boolean
	return os.clock() < PlayerState.Get(player).frozenUntil
end

function PlayerState.GetRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Can move, act and be hit.
function PlayerState.IsActive(player: Player): boolean
	return PlayerState.GetRoot(player) ~= nil and not PlayerState.Get(player).knocked
end

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

return PlayerState
