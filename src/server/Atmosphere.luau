--!strict
-- Lighting mood per theme. Lighting changes made on the server replicate to every player.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Themes = require(game:GetService("ReplicatedStorage").Shared.Themes)

local Atmosphere = {}

local function ensure<T>(className: string, name: string): T
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing :: any
	end
	local effect = Instance.new(className :: any)
	effect.Name = name
	effect.Parent = Lighting
	return effect :: any
end

function Atmosphere.Apply(theme: Themes.Theme)
	local tween = TweenInfo.new(2, Enum.EasingStyle.Sine)

	TweenService:Create(Lighting, tween, {
		ClockTime = theme.clockTime,
		Ambient = theme.ambient,
		OutdoorAmbient = theme.ambient:Lerp(Color3.new(1, 1, 1), 0.25),
	}):Play()
	Lighting.Brightness = 2.2
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true

	local atmosphere = ensure("Atmosphere", "ThemeAtmosphere") :: Atmosphere
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.1
	TweenService:Create(atmosphere, tween, {
		Color = theme.atmosphereColor,
		Decay = theme.atmosphereColor:Lerp(Color3.fromRGB(90, 40, 30), 0.5),
		Haze = theme.haze,
		Glare = 0.4,
	}):Play()

	local bloom = ensure("BloomEffect", "ThemeBloom") :: BloomEffect
	bloom.Intensity = 0.6
	bloom.Size = 28
	bloom.Threshold = 1.6

	local rays = ensure("SunRaysEffect", "ThemeSunRays") :: SunRaysEffect
	rays.Intensity = 0.06
	rays.Spread = 0.6

	local grade = ensure("ColorCorrectionEffect", "ThemeGrade") :: ColorCorrectionEffect
	grade.Contrast = 0.08
	grade.Saturation = 0.12
	TweenService:Create(grade, tween, { TintColor = theme.tint }):Play()
end

return Atmosphere
