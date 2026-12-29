local Config = require(script.Parent.Parent.Config.Movement)

local MoveRules = {}

local INPUT_DEADZONE = 0.1
local DIAGONAL_TIE = 0.01

function MoveRules.toCameraFrame(worldDirection: Vector3, cameraLook: Vector3): Vector2
	local flat = Vector3.new(cameraLook.X, 0, cameraLook.Z)
	if flat.Magnitude < 1e-4 then
		return Vector2.zero
	end
	local forward = flat.Unit
	local right = Vector3.new(-forward.Z, 0, forward.X)
	return Vector2.new(worldDirection:Dot(right), worldDirection:Dot(forward))
end

function MoveRules.direction(input: Vector2, sideBias: number?): string
	if input.Magnitude < INPUT_DEADZONE then
		return "Forward"
	end
	local side = math.abs(input.X) * (sideBias or 1)
	if side + DIAGONAL_TIE >= math.abs(input.Y) then
		return if input.X > 0 then "Right" else "Left"
	end
	return if input.Y > 0 then "Forward" else "Back"
end

function MoveRules.heldSpeed(status): number?
	local slowest = nil
	for name, speed in Config.HeldSpeeds do
		if status:Has(name) and (not slowest or speed < slowest) then
			slowest = speed
		end
	end
	return slowest
end

function MoveRules.wantsSprint(input: Vector2, currentSpeed: number, status): boolean
	if status:Has("Rooted", "NoSprint", "Attacking", "Skill") then
		return false
	end
	if MoveRules.heldSpeed(status) then
		return false
	end
	return currentSpeed > Config.SprintMinimumSpeed and input.Y > Config.SprintForwardInput
end

function MoveRules.walkSpeed(sprinting: boolean, facing: number, status): number
	if status:Has("Rooted") then
		return 0
	end
	local held = MoveRules.heldSpeed(status) or status:Value("WalkSpeedOverride")
	if held then
		return held
	end

	local speed = Config.WalkSpeed + (status:Value("WalkSpeedBonus") or 0)
	if sprinting then
		speed += Config.SprintBonus
	end
	if facing < Config.BackpedalFacing then
		speed -= Config.BackpedalPenalty
	end
	return speed
end

function MoveRules.canTurn(status, isCameraLed: boolean?): boolean
	if status:Has("ForceTurn") then
		return true
	elseif status:Has("Lunging") and not isCameraLed then
		return false
	end
	return not status:Has("NoTurn", "Ragdolled")
end

function MoveRules.state(airborne: boolean, moving: boolean, sprinting: boolean): string
	if airborne then
		return "Fall"
	elseif not moving then
		return "Idle"
	end
	return if sprinting then "Run" else "Walk"
end

function MoveRules.clipSpeed(state: string, flatSpeed: number): number
	if state ~= "Walk" and state ~= "Run" then
		return 1
	end
	local authored = if state == "Run" then Config.RunClipSpeed else Config.WalkClipSpeed
	local range = Config.ClipSpeedRange
	return math.clamp(flatSpeed / authored, range.Min, range.Max)
end

function MoveRules.lean(sideSpeed: number): number
	return -math.clamp(sideSpeed * Config.LeanPerSpeed, -Config.LeanLimit, Config.LeanLimit)
end

function MoveRules.jumpSpeed(height: number, gravity: number): number
	return math.sqrt(2 * gravity * height)
end

function MoveRules.capRise(rise: number, jumpSpeed: number): number
	return if rise > jumpSpeed * Config.Jump.CapMargin then jumpSpeed else rise
end

function MoveRules.landing(fallSpeed: number)
	local landing = Config.Landing
	if fallSpeed < landing.HeavyFallSpeed then
		return landing.Heavy
	elseif fallSpeed < landing.HardFallSpeed then
		return landing.Hard
	end
	return landing.Soft
end

return MoveRules
