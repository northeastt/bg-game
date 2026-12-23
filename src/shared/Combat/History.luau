local Framework = script.Parent.Parent
local HitBox = require(Framework.Rules.HitBox)

local History = {}
History.__index = History

local KEEP_TIME = 1.2

function History.new()
	return setmetatable({ samples = {} }, History)
end

function History:Record(id: number, at: number, position: Vector3, look: Vector3)
	local samples = self.samples[id]
	if not samples then
		samples = {}
		self.samples[id] = samples
	end
	table.insert(samples, { At = at, Position = position, Look = look })
	while samples[1].At < at - KEEP_TIME do
		table.remove(samples, 1)
	end
end

function History:Forget(id: number)
	self.samples[id] = nil
end

function History:Find(id: number, at: number)
	local samples = self.samples[id]
	if not samples then
		return nil
	end
	for index = #samples, 1, -1 do
		if samples[index].At <= at then
			return samples[index]
		end
	end
	return samples[1]
end

function History:PositionAt(id: number, at: number): Vector3?
	local sample = self:Find(id, at)
	return sample and sample.Position
end

function History:LookAt(id: number, at: number): Vector3?
	local sample = self:Find(id, at)
	return sample and sample.Look
end

function History:IsNear(id: number, position: Vector3, from: number, till: number, slack: number): boolean
	local previous = nil
	for _, sample in self.samples[id] or {} do
		if sample.At > till then
			break
		end
		if sample.At >= from then
			local start = if previous then previous.Position else sample.Position
			if HitBox.distanceToPath(position, start, sample.Position) <= slack then
				return true
			end
		end
		previous = sample
	end
	return previous ~= nil and (previous.Position - position).Magnitude <= slack
end

return History
