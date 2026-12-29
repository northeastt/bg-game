local CameraRules = {}

local EYE = Vector3.yAxis * 1.5

function CameraRules.steady(root: CFrame, shiftLockView: CFrame?): Vector3
	local extra = EYE - root:VectorToWorldSpace(EYE)
	if shiftLockView then
		local seen = shiftLockView:VectorToObjectSpace(extra)
		return Vector3.new(seen.X, seen.Y, -seen.Z)
	end
	return root:VectorToObjectSpace(extra)
end

return CameraRules
