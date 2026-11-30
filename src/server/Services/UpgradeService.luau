--!strict
-- Buying upgrades. The client only asks; the server checks the price and level.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)
local DataService = require(script.Parent.DataService)
local HazardService = require(script.Parent.HazardService)
local SafetyEventService = require(script.Parent.SafetyEventService)

local UpgradeService = {}

function UpgradeService.Init()
	Remotes.BuyUpgrade.OnServerEvent:Connect(function(player: Player, id: unknown)
		if typeof(id) ~= "string" then
			return
		end
		local def = Upgrades.ById[id]
		if not def then
			return
		end
		local level = DataService.GetUpgrade(player, id)
		if level >= def.maxLevel then
			SafetyEventService.Tip(player, `{def.icon} {def.name} is already maxed!`)
			return
		end
		local cost = Upgrades.Cost(id, level)
		if not DataService.TrySpend(player, cost) then
			SafetyEventService.Tip(player, "Not enough coins yet. Rescue more pets!", false)
			return
		end
		DataService.SetUpgrade(player, id, level + 1)
		HazardService.ApplyMovement(player)
		player:SetAttribute("CarryMax", Upgrades.CarryCapacity(DataService.GetUpgrade(player, "Carry")))
		SafetyEventService.Tip(player, `{def.icon} {def.name} upgraded: {def.describe(level + 1)}`)
	end)
end

return UpgradeService
