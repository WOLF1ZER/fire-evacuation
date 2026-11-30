--!strict
-- Alarm sound + pulsing red tint while evacuating.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local AlarmController = {}

local active = false
local token = 0

function AlarmController.Start()
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "AlarmTint"
	tint.Enabled = false
	tint.Parent = Lighting

	local sound: Sound? = nil
	if Config.Sounds.Alarm ~= "" then
		local s = Instance.new("Sound")
		s.SoundId = Config.Sounds.Alarm
		s.Looped = true
		s.Volume = 0.5
		s.Parent = SoundService
		sound = s
	end

	local function setActive(on: boolean)
		if on == active then
			return
		end
		active = on
		token += 1
		local myToken = token
		tint.Enabled = on
		if sound then
			if on then
				sound:Play()
			else
				sound:Stop()
			end
		end
		if on then
			task.spawn(function()
				local t = 0
				while active and token == myToken do
					t += task.wait()
					local pulse = (math.sin(t * 5) + 1) / 2
					tint.TintColor = Color3.new(1, 1 - 0.25 * pulse, 1 - 0.25 * pulse)
				end
			end)
		end
	end

	Remotes.PhaseChanged.OnClientEvent:Connect(function(info: Types.PhaseInfo)
		setActive(info.phase == "Evacuation")
	end)
end

return AlarmController
