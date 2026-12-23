local ShakeRules = {}

local FREQUENCY = 18
local RISE_TIME = 0.03

function ShakeRules.envelope(age: number, duration: number): number
	if age < 0 or age >= duration then
		return 0
	end
	local rise = math.min(age / RISE_TIME, 1)
	local remaining = 1 - age / duration
	return rise * remaining * remaining
end

function ShakeRules.offset(shake, age: number): Vector3
	local time = age * FREQUENCY
	local direction = Vector3.new(
		math.noise(time, shake.Seed, 0),
		math.noise(time, shake.Seed, 50),
		math.noise(time, shake.Seed, 100)
	)
	return direction * shake.Strength * ShakeRules.envelope(age, shake.Duration)
end

return ShakeRules
