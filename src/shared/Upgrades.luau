--!strict
-- Upgrades bought with coins. The shop UI and the server both read this file.

local Types = require(script.Parent.Types)

export type UpgradeDef = {
	id: Types.UpgradeId,
	name: string,
	icon: string,
	maxLevel: number,
	baseCost: number,
	growth: number,
	describe: (level: number) -> string,
}

local module = {}

function module.WalkSpeed(level: number): number
	return 16 + level
end

function module.CarryCapacity(level: number): number
	return 1 + level
end

-- Multiplies smoke exposure while standing upright.
function module.SmokeFactor(level: number): number
	return 1 - 0.12 * level
end

function module.ExtinguisherCharges(level: number): number
	return 3 + level * 2
end

module.List = {
	{
		id = "Speed",
		name = "Running Shoes",
		icon = "👟",
		maxLevel = 14,
		baseCost = 40,
		growth = 1.55,
		describe = function(level: number)
			return `Speed {module.WalkSpeed(level)}`
		end,
	},
	{
		id = "Carry",
		name = "Rescue Backpack",
		icon = "🎒",
		maxLevel = 9,
		baseCost = 60,
		growth = 1.7,
		describe = function(level: number)
			return `Carry {module.CarryCapacity(level)} pets`
		end,
	},
	{
		id = "Mask",
		name = "Smoke Mask",
		icon = "😷",
		maxLevel = 5,
		baseCost = 150,
		growth = 2,
		describe = function(level: number)
			return `{math.floor((1 - module.SmokeFactor(level)) * 100 + 0.5)}% less smoke`
		end,
	},
	{
		id = "Extinguisher",
		name = "Bigger Extinguisher",
		icon = "🧯",
		maxLevel = 5,
		baseCost = 100,
		growth = 1.8,
		describe = function(level: number)
			return `{module.ExtinguisherCharges(level)} sprays`
		end,
	},
} :: { UpgradeDef }

module.ById = {} :: { [string]: UpgradeDef }
for _, def in module.List do
	module.ById[def.id] = def
end

-- Cost to go from `level` to `level + 1`.
function module.Cost(id: string, level: number): number
	local def = module.ById[id]
	return math.floor(def.baseCost * def.growth ^ level)
end

return module
