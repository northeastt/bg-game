local Framework = script.Parent.Parent
local Config = require(Framework.Config.View).HeadCamera
local Curves = require(script.Parent.Curves)

local CameraRules = {}

local STANDING = Vector3.yAxis * 1.5

function CameraRules.target(headFromRoot: Vector3): Vector3
	return STANDING:Lerp(headFromRoot, Config.Follow) + Vector3.yAxis * Config.Height
end

function CameraRules.ease(current: Vector3, target: Vector3, deltaTime: number): Vector3
	return current:Lerp(target, Curves.approach(Config.Speed, deltaTime))
end

function CameraRules.toCameraOffset(fromRoot: Vector3, root: CFrame, shiftLockView: CFrame?): Vector3
	local extra = fromRoot - root:VectorToWorldSpace(STANDING)
	if shiftLockView then
		local seen = shiftLockView:VectorToObjectSpace(extra)
		return Vector3.new(seen.X, seen.Y, -seen.Z)
	end
	return root:VectorToObjectSpace(extra)
end

return CameraRules
