local Framework = script.Parent.Parent
local Config = require(Framework.Config.LockOn)
local Curves = require(script.Parent.Curves)

local AimRules = {}

local TAU = math.pi * 2

local function toAngles(look: Vector3): (number, number)
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end

local function fromAngles(yaw: number, pitch: number): Vector3
	local flat = math.cos(pitch)
	return Vector3.new(-math.sin(yaw) * flat, math.sin(pitch), -math.cos(yaw) * flat)
end

local function shortestTurn(angle: number): number
	return (angle + math.pi) % TAU - math.pi
end

local function turn(difference: number, rate: number, cap: number, deltaTime: number): number
	local step = difference * Curves.approach(rate, deltaTime)
	local limit = cap * deltaTime
	return math.clamp(step, -limit, limit)
end

function AimRules.score(cameraLook: Vector3, offset: Vector3): number?
	local distance = offset.Magnitude
	if distance > Config.AcquireDistance or distance < 1e-3 then
		return nil
	end
	local angle = cameraLook:Angle(offset)
	if angle > Config.AcquireAngle then
		return nil
	end
	return angle + distance * Config.DistanceWeight
end

function AimRules.pick(scores: { [any]: number }, current: any): any
	local best, bestScore = nil, math.huge
	for target, score in scores do
		if score < bestScore then
			best, bestScore = target, score
		end
	end
	local currentScore = current and scores[current]
	if currentScore and currentScore - bestScore < Config.SwitchMargin then
		return current
	end
	return best
end

function AimRules.steer(look: Vector3, offset: Vector3, deltaTime: number): Vector3
	local aim = offset.Unit
	aim = Vector3.new(aim.X, math.clamp(aim.Y, -Config.PitchLimit, Config.PitchLimit), aim.Z).Unit
	if look:Angle(aim) < Config.RestAngle then
		return look
	end

	local yaw, pitch = toAngles(look)
	local aimYaw, aimPitch = toAngles(aim)
	yaw += turn(shortestTurn(aimYaw - yaw), Config.YawRate, Config.YawCap, deltaTime)
	pitch += turn(aimPitch - pitch, Config.PitchRate, Config.PitchCap, deltaTime)
	return fromAngles(yaw, pitch)
end

return AimRules
