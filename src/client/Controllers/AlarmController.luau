--!strict
-- Fire alarm while a wave is coming: pulsing red tint + sound.
--   * Config.Sounds.Alarm set: that sound loops during the warning.
--   * Otherwise: urgent beeps (Config.Sounds.AlarmBeep) that get faster as the
--     countdown runs out, like a real alarm panel.
-- During the wave itself the beeping stops (the wave's own rumble takes over).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Sounds = require(script.Parent.Parent.Sounds)

local AlarmController = {}

local state: Types.WaveState = { phase = "Calm", waveNumber = 0 }
local token = 0

function AlarmController.Start()
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "AlarmTint"
	tint.Enabled = false
	tint.Parent = Lighting

	local loop: Sound? = nil

	local function update()
		token += 1
		local myToken = token
		local warning = state.phase == "Warning"
		local danger = warning or state.phase == "Wave"
		tint.Enabled = danger

		if loop then
			loop:Destroy()
			loop = nil
		end
		if warning and Config.Sounds.Alarm.id ~= "" then
			loop = Sounds.Loop("Alarm")
		end

		if danger then
			-- Pulse the screen red
			task.spawn(function()
				local t = 0
				while token == myToken do
					t += task.wait()
					local pulse = (math.sin(t * 6) + 1) / 2
					tint.TintColor = Color3.new(1, 1 - 0.3 * pulse, 1 - 0.3 * pulse)
				end
			end)
		end
		if warning and Config.Sounds.Alarm.id == "" then
			-- Beep-beep-beep, faster as the countdown runs out
			task.spawn(function()
				while token == myToken do
					local left = if state.endsAt then state.endsAt - workspace:GetServerTimeNow() else 5
					Sounds.Play("AlarmBeep")
					task.wait(0.14)
					if token ~= myToken then
						break
					end
					Sounds.Play("AlarmBeep")
					task.wait(math.clamp(left / 8, 0.25, 0.75))
				end
			end)
		end
	end

	Remotes.WaveState.OnClientEvent:Connect(function(newState: Types.WaveState)
		local changed = newState.phase ~= state.phase
		state = newState
		if changed then
			update()
		end
	end)
end

return AlarmController
