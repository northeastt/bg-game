local Check = {}

local FARTHEST = 1e6

function Check.isNumber(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

function Check.isVector(value: any): boolean
	return typeof(value) == "Vector3" and value == value and value.Magnitude < FARTHEST
end

return Check
