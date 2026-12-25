local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Clips = require(Framework.Motion.Clips)
local Curves = require(Framework.Rules.Curves)
local Moves = require(Framework.Moves)
local View = require(Framework.Config.View).Legs

local Legs = {}
Legs.__index = Legs

local STALE = 1e-3
local NONE = 0.01
local HIP = Vector3.new(0, -1, 0)
local HIPS = { "Right Hip", "Left Hip" }

local function isSame(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < STALE
		and (a.LookVector - b.LookVector).Magnitude < STALE
		and (a.UpVector - b.UpVector).Magnitude < STALE
end

local function jointTo(model: Model, part: Instance?): Motor6D?
	for _, item in model:GetDescendants() do
		if part and item:IsA("Motor6D") and item.Part1 == part then
			return item
		end
	end
	return nil
end

function Legs.swingsOf(kitName: string): { [string]: boolean }
	local swings = {}
	for _, move in Moves.Kit(kitName).Attack do
		local id = move.Animation and Clips.idOf(kitName, move.Animation)
		if id then
			swings[id] = true
		end
	end
	return swings
end

function Legs.new(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local torso = model:FindFirstChild("Torso")
	local hips = {}
	for _, name in HIPS do
		local hip = torso and torso:FindFirstChild(name)
		if hip then
			table.insert(hips, hip)
		end
	end
	return setmetatable({
		root = root,
		joint = root and jointTo(model, torso),
		hips = hips,
		clip = {},
		written = {},
		amount = 0,
	}, Legs)
end

function Legs:Swing(track: AnimationTrack)
	self.track = track
end

function Legs:IsSwinging(): boolean
	local track = self.track
	return track ~= nil and (track.IsPlaying or track.WeightCurrent > NONE)
end

function Legs:Step(deltaTime: number)
	local joint = self.joint
	local isSwinging = self:IsSwinging()
	if not joint or (not isSwinging and self.amount < NONE) then
		self.amount = 0
		table.clear(self.written)
		return
	end

	local velocity = self.root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local target = if isSwinging then math.clamp(speed / View.FullSpeed, 0, 1) else 0
	self.amount = math.lerp(self.amount, target, Curves.approach(View.Rate, deltaTime))

	local scale = joint.Part1.Size.Y / 2
	local torso = joint.C0 * joint.Transform * joint.C1:Inverse()
	local rest = joint.C0 * joint.C1:Inverse()
	local waist = torso * (HIP * scale)
	local restWaist = rest * (HIP * scale)
	local height = math.clamp(restWaist.Y, waist.Y - View.Sink * scale, waist.Y + View.Sink * scale)
	local free = rest.Rotation + Vector3.new(waist.X, height, waist.Z) - rest.Rotation * (HIP * scale)
	local pelvis = torso:Lerp(free, self.amount)
	local offset = torso:Inverse() * pelvis

	for _, hip in self.hips do
		local written = self.written[hip]
		if not written or not isSame(hip.Transform, written) then
			self.clip[hip] = hip.Transform
		end
		local transform = hip.C0:Inverse() * offset * hip.C0 * self.clip[hip]
		self.written[hip] = transform
		hip.Transform = transform
	end
end

return Legs
