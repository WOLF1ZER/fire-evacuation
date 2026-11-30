--!strict
-- Firefighter ranks unlocked by XP.

export type Rank = { name: string, minXp: number }

local Ranks: { Rank } = {
	{ name = "Cadet", minXp = 0 },
	{ name = "Trainee", minXp = 500 },
	{ name = "Firefighter", minXp = 1500 },
	{ name = "Lieutenant", minXp = 4000 },
	{ name = "Captain", minXp = 9000 },
	{ name = "Chief", minXp = 20000 },
}

local module = {}
module.List = Ranks

function module.ForXp(xp: number): Rank
	local current = Ranks[1]
	for _, rank in Ranks do
		if xp >= rank.minXp then
			current = rank
		end
	end
	return current
end

return module
