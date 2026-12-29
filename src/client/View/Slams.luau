local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local HitBox = require(Framework.Rules.HitBox)
local MapCast = require(Framework.Util.MapCast)

local Effects = require(script.Parent.Effects)
local Rivals = require(script.Parent.Parent.Combat.Rivals)

local Slams = {}
Slams.__index = Slams

local PROBE_FROM = Vector3.yAxis * 3
local PROBE = -Vector3.yAxis * 60
local MOST_BODIES = 12

local function bodyOf(part: Instance): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	while model and not model:FindFirstChildOfClass("Humanoid") do
		model = model:FindFirstAncestorOfClass("Model")
	end
	return model
end

local function floorUnder(model: Model, position: Vector3): Vector3?
	local params = MapCast.params(model)
	for _ = 1, MOST_BODIES do
		local floor = workspace:Raycast(position + PROBE_FROM, PROBE, params)
		local body = floor and bodyOf(floor.Instance)
		if not body then
			return floor and floor.Position
		end
		params:AddToFilter(body)
	end
	return nil
end

function Slams.follow(move, model: Model, elapsed: number, isGoing: () -> boolean)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local self = setmetatable({ move = move, model = model, root = root, isHeld = false }, Slams)
	if not move.Ground or not root then
		return self
	end

	local landsAt = os.clock() + move.Hits[1].At - elapsed
	self.step = RunService.Heartbeat:Connect(function()
		if not isGoing() or not root.Parent then
			self:Stop()
		elseif os.clock() >= landsAt and not self.isHeld then
			self:Burst()
		end
	end)
	return self
end

function Slams:Hold()
	self.isHeld = true
end

function Slams:Stop()
	if self.step then
		self.step:Disconnect()
		self.step = nil
	end
end

function Slams:Burst()
	if not self.step then
		return
	end
	self:Stop()
	local look = HitBox.flat(self.root.CFrame.LookVector)
	local floor = floorUnder(self.model, self:Spot(look))
	if floor then
		Effects.play(self.move.Ground.Effect, CFrame.lookAlong(floor, look))
	end
end

function Slams:Spot(look: Vector3): Vector3
	local position = self.root.Position
	local box = self.move.Hits[1].Box
	local nearest, spot = math.huge, position + look * self.move.Ground.Ahead
	for _, other in Rivals.others(self.model:GetAttribute("FighterId")) do
		local distance = (other.Position - position).Magnitude
		if distance < nearest and HitBox.contains(position, look, box, other.Position) then
			nearest, spot = distance, other.Position
		end
	end
	return spot
end

return Slams
