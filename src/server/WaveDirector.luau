--!strict
-- The "AI director" for waves (like Left 4 Dead's director, but it also teaches).
--
--   * Skill: tracks how often players get caught. Doing great -> harder, faster waves.
--     Struggling -> easier, slower waves.
--   * Teaching: notices WHICH lesson players keep failing (smoke vs fire) and gives them
--     more practice with that element, slightly slowed down so they can succeed.
--   * Tutorial: the first waves on a new server are fixed and easy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local WaveTypes = require(ReplicatedStorage.Shared.WaveTypes)

export type WaveResult = {
	touched: number, -- players the wave reached outside the station
	caughtBySmoke: number,
	caughtByFire: number,
}

export type Choice = { wave: WaveTypes.WaveType, speedMultiplier: number }

local TUTORIAL: { string } = { "Smoke", "Fire" }
local MEMORY = 5 -- how many recent waves the director remembers

local WaveDirector = {}
WaveDirector.__index = WaveDirector

export type Director = typeof(setmetatable(
	{} :: { waveCount: number, history: { WaveResult } },
	WaveDirector
))

function WaveDirector.new(): Director
	return setmetatable({ waveCount = 0, history = {} }, WaveDirector)
end

-- 0 = everyone keeps getting caught, 1 = nobody gets caught.
function WaveDirector.Skill(self: Director): number
	local touched, caught = 0, 0
	for _, r in self.history do
		touched += r.touched
		caught += r.caughtBySmoke + r.caughtByFire
	end
	if touched == 0 then
		return 0.5
	end
	return 1 - caught / touched
end

-- Which element players are failing at most (nil = no clear weakness).
function WaveDirector.Weakness(self: Director): string?
	local smoke, fire = 0, 0
	for _, r in self.history do
		smoke += r.caughtBySmoke
		fire += r.caughtByFire
	end
	if smoke >= fire + 2 then
		return "Smoke"
	elseif fire >= smoke + 2 then
		return "Fire"
	end
	return nil
end

function WaveDirector.Choose(self: Director): Choice
	self.waveCount += 1
	if self.waveCount <= Config.Waves.TutorialWaves then
		local id = TUTORIAL[((self.waveCount - 1) % #TUTORIAL) + 1]
		return { wave = WaveTypes[id], speedMultiplier = 0.85 }
	end

	local skill = self:Skill()
	local weakness = self:Weakness()

	local total = 0
	local weighted: { { wave: WaveTypes.WaveType, weight: number } } = {}
	for _, wave in WaveTypes do
		local weight = wave.weight
		-- Skilled players get more hard waves; struggling players more easy ones.
		local hardness = (wave.difficulty - 1) / 2 -- 0..1
		weight *= 0.4 + (if hardness > 0 then skill * 1.6 * hardness else (1 - skill) * 1.2 + 0.6)
		-- Extra practice for the lesson they keep failing.
		if weakness and wave.element == weakness then
			weight *= 1.8
		end
		total += weight
		table.insert(weighted, { wave = wave, weight = weight })
	end

	local roll = math.random() * total
	local picked = weighted[1].wave
	for _, entry in weighted do
		roll -= entry.weight
		if roll <= 0 then
			picked = entry.wave
			break
		end
	end

	local speed = 0.85 + 0.35 * skill -- 0.85x .. 1.2x
	if weakness and picked.element == weakness then
		speed = math.min(speed, 0.95) -- practice, not punishment
	end
	return { wave = picked, speedMultiplier = speed }
end

function WaveDirector.Report(self: Director, result: WaveResult)
	table.insert(self.history, result)
	if #self.history > MEMORY then
		table.remove(self.history, 1)
	end
end

return WaveDirector
