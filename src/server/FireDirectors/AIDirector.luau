--!strict
-- Co-op fire director: picks a random start, sometimes blocks an exit mid-round,
-- and adapts the spread speed to how the team is doing (like Left 4 Dead's "AI director").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local FireDirector = require(script.Parent.FireDirector)

local AIDirector = {}

function AIDirector.new(): FireDirector.FireDirector
	local blockTask: thread? = nil

	local director: FireDirector.FireDirector = {
		name = "AI",

		start = function(api)
			local origins = api.getFireOrigins()
			if #origins > 0 then
				local origin = origins[math.random(1, #origins)]
				api.igniteNearest(origin.Position)
			end

			local exits = api.getBlockableExits()
			if #exits > 0 and math.random() < Config.BlockExitChance then
				-- Block an exit a bit later, so players who memorised one route must adapt.
				blockTask = task.delay(math.random(25, 45), function()
					local exit = exits[math.random(1, #exits)]
					api.igniteNearest(exit.Position)
				end)
			end
		end,

		spreadMultiplier = function(api)
			-- Slowly ramps up to +50% over two minutes.
			local multiplier = 1 + math.min(api.getElapsed() / 120, 1) * 0.5

			local counts = api.getPlayerCounts()
			if counts.total > 0 then
				if counts.knockedOut / counts.total >= 0.5 then
					multiplier *= 0.6 -- team is struggling: ease off
				end
				if counts.escaped / counts.total >= 0.5 then
					multiplier *= 1.3 -- half the team is out: pressure the rest
				end
			end
			return multiplier
		end,

		stop = function()
			if blockTask then
				pcall(task.cancel, blockTask)
				blockTask = nil
			end
		end,
	}

	return director
end

return AIDirector
