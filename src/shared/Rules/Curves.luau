local Curves = {}

function Curves.cubicOut(alpha: number): number
	return 1 - (1 - alpha) ^ 3
end

function Curves.smootherstep(alpha: number): number
	return alpha * alpha * alpha * (alpha * (alpha * 6 - 15) + 10)
end

function Curves.approach(rate: number, deltaTime: number): number
	return 1 - math.exp(-rate * deltaTime)
end

function Curves.keyed(points: { Vector2 }, time: number): number
	local previous = points[1]
	for _, point in points do
		if time < point.X then
			local alpha = (time - previous.X) / (point.X - previous.X)
			return math.lerp(previous.Y, point.Y, alpha)
		end
		previous = point
	end
	return previous.Y
end

return Curves
