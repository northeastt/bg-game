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

return Curves
