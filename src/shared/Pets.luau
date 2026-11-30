--!strict
-- Pets trapped in the building. Rarer pets are deeper in the maze, closer to the fire.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic"

export type PetDef = {
	id: string,
	name: string,
	emoji: string,
	rarity: Rarity,
	income: number, -- coins per second once rescued
}

local RarityColors: { [Rarity]: Color3 } = {
	Common = Color3.fromRGB(200, 200, 200),
	Uncommon = Color3.fromRGB(90, 200, 90),
	Rare = Color3.fromRGB(70, 140, 255),
	Epic = Color3.fromRGB(170, 80, 255),
	Legendary = Color3.fromRGB(255, 190, 40),
	Mythic = Color3.fromRGB(255, 70, 110),
}

local RarityOrder: { Rarity } = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

local List: { PetDef } = {
	{ id = "Kitten", name = "Kitten", emoji = "🐱", rarity = "Common", income = 1 },
	{ id = "Puppy", name = "Puppy", emoji = "🐶", rarity = "Common", income = 1 },
	{ id = "Bunny", name = "Bunny", emoji = "🐰", rarity = "Uncommon", income = 3 },
	{ id = "Hamster", name = "Hamster", emoji = "🐹", rarity = "Uncommon", income = 3 },
	{ id = "Parrot", name = "Parrot", emoji = "🦜", rarity = "Rare", income = 8 },
	{ id = "Fox", name = "Fox", emoji = "🦊", rarity = "Rare", income = 8 },
	{ id = "Panda", name = "Panda", emoji = "🐼", rarity = "Epic", income = 20 },
	{ id = "Dalmatian", name = "Golden Dalmatian", emoji = "🐕", rarity = "Legendary", income = 60 },
	{ id = "Phoenix", name = "Baby Phoenix", emoji = "🐤", rarity = "Mythic", income = 150 },
}

local ById: { [string]: PetDef } = {}
local ByRarity: { [string]: { PetDef } } = {}
for _, pet in List do
	ById[pet.id] = pet
	local bucket = ByRarity[pet.rarity]
	if not bucket then
		bucket = {}
		ByRarity[pet.rarity] = bucket
	end
	table.insert(bucket, pet)
end

-- depth: 0 = next to the fire station, 1 = right by the fire core.
type Weights = { Common: number, Uncommon: number, Rare: number, Epic: number, Legendary: number, Mythic: number }

local function rarityWeights(depth: number): Weights
	return {
		Common = 60 * (1 - depth) + 4,
		Uncommon = 25,
		Rare = 4 + 26 * depth,
		Epic = 0.5 + 14 * depth ^ 2,
		Legendary = 0.1 + 6 * depth ^ 3,
		Mythic = 0.02 + 1.5 * depth ^ 4,
	}
end

local module = {}
module.List = List
module.ById = ById
module.RarityColors = RarityColors
module.RarityOrder = RarityOrder

function module.RollForDepth(depth: number): PetDef
	local weights = rarityWeights(math.clamp(depth, 0, 1))
	local total = 0
	for _, rarity in RarityOrder do
		total += weights[rarity]
	end
	local roll = math.random() * total
	for _, rarity in RarityOrder do
		roll -= weights[rarity]
		if roll <= 0 then
			local bucket = ByRarity[rarity]
			return bucket[math.random(1, #bucket)]
		end
	end
	return List[1]
end

return module
