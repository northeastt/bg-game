local UserInputService = game:GetService("UserInputService")

local settings = UserSettings():GetService("UserGameSettings")

local Facing = {}

local holds = 0

local function isMouseLocked(): boolean
	return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
end

function Facing.isCameraLed(): boolean
	return settings.RotationType == Enum.RotationType.CameraRelative
end

function Facing.Hold(): () -> ()
	holds += 1
	settings.RotationType = Enum.RotationType.CameraRelative

	local isHeld = true
	return function()
		if not isHeld then
			return
		end
		isHeld = false
		holds -= 1
		if holds == 0 and not isMouseLocked() then
			settings.RotationType = Enum.RotationType.MovementRelative
		end
	end
end

function Facing.HoldFor(seconds: number)
	task.delay(seconds, Facing.Hold())
end

return Facing
