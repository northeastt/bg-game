local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local ShakeRules = require(Framework.Rules.ShakeRules)
local View = require(Framework.Config.View)

local Shake = {}
Shake.__index = Shake

function Shake.new()
	return setmetatable({ active = {} }, Shake)
end

function Shake:Play(strength: number, duration: number)
	table.insert(self.active, {
		Strength = strength * View.ShakeAmount,
		Duration = duration,
		StartedAt = os.clock(),
		Seed = math.random() * 1000,
	})
end

function Shake:Offset(): Vector3
	local now = os.clock()
	local offset = Vector3.zero
	for index = #self.active, 1, -1 do
		local shake = self.active[index]
		local age = now - shake.StartedAt
		if age >= shake.Duration then
			table.remove(self.active, index)
		else
			offset += ShakeRules.offset(shake, age)
		end
	end
	return offset
end

return Shake
