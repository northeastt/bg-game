local Framework = script.Parent.Parent
local Config = require(Framework.Config.Dash)
local Curves = require(script.Parent.Curves)

local DashRules = {}

local ACTIONS = { Left = "SideDash", Right = "SideDash", Back = "BackDash", Forward = "FrontDash" }

function DashRules.isSide(direction: string): boolean
	return direction == "Left" or direction == "Right"
end

function DashRules.action(direction: string, status): string
	local canEvade = status:Has("Ragdolled") and not status:Has("EvasiveCooldown")
	return if canEvade and direction ~= "Forward" then "Evasive" else ACTIONS[direction]
end

function DashRules.start(fighter, action: string, at: number, id: number)
	local status = fighter.Status
	local rules = Config.Actions[action]
	status:Span("Dashing", at, at + rules.Duration, nil, id)
	status:Cut("Blocking", at)
	if action == "Evasive" then
		status:Cut("Ragdolled", at)
		status:Cut("Immune", at)
	end
	for name, duration in rules.Cooldowns do
		status:Span(name, at, at + duration, nil, id)
	end
	if rules.ImmuneTime then
		status:Span("Immune", at, at + rules.ImmuneTime, nil, id)
	end
end

function DashRules.speedAt(direction: string, elapsed: number): number
	local kind = Config.Kinds[direction]
	if kind.Curve == "Falloff" then
		return math.max(kind.EndSpeed, kind.StartSpeed * kind.KeepPerFrame ^ (elapsed * 60))
	end
	local alpha = math.clamp(elapsed / kind.Duration, 0, 1)
	return math.lerp(kind.StartSpeed, kind.EndSpeed, Curves.cubicOut(alpha))
end

function DashRules.aim(current: Vector3?, look: Vector3, move: Vector3, cameraLook: Vector3?): Vector3
	if cameraLook then
		return cameraLook
	end
	return current or (if move.Magnitude > 0 then move.Unit else look)
end

function DashRules.approach(speed: number, gap: number): number
	local approach = Config.Kinds.Forward.Approach
	return math.min(speed, math.max((gap - approach.Gap) / approach.Time, 0))
end

return DashRules
