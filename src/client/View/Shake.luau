local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local ShakeRules = require(Framework.Rules.ShakeRules)

local Shake = {}
Shake.__index = Shake

local STEP_NAME = "CameraShake"

function Shake.new(character)
	local self = setmetatable({ character = character, active = {} }, Shake)
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value - 1, function()
		self:Step()
	end)
	character.Cleanup:Add(function()
		RunService:UnbindFromRenderStep(STEP_NAME)
		character.Humanoid.CameraOffset = Vector3.zero
	end)
	return self
end

function Shake:Play(strength: number, duration: number)
	table.insert(self.active, {
		Strength = strength,
		Duration = duration,
		StartedAt = os.clock(),
		Seed = math.random() * 1000,
	})
end

function Shake:Step()
	if #self.active == 0 then
		return
	end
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
	self.character.Humanoid.CameraOffset = offset
end

return Shake
