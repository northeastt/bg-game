local Config = require(script.Parent.Parent.Config.Combat).Reach

local HitBox = {}

function HitBox.flat(look: Vector3): Vector3
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
end

function HitBox.frame(position: Vector3, look: Vector3, box): CFrame
	return CFrame.lookAlong(position, HitBox.flat(look)) * CFrame.new(box.Offset)
end

function HitBox.contains(position: Vector3, look: Vector3, box, target: Vector3): boolean
	local offset = HitBox.frame(position, look, box):PointToObjectSpace(target)
	local reach = box.Size / 2 + Config.BodyPad
	return math.abs(offset.X) <= reach.X
		and math.abs(offset.Y) <= reach.Y
		and math.abs(offset.Z) <= reach.Z
end

function HitBox.distanceToPath(point: Vector3, from: Vector3, to: Vector3): number
	local path = to - from
	local length = path:Dot(path)
	local alpha = if length > 1e-6 then math.clamp((point - from):Dot(path) / length, 0, 1) else 0
	return (point - (from + path * alpha)).Magnitude
end

return HitBox
