local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Clips = require(Framework.Motion.Clips)
local Moves = require(Framework.Moves)

local Rivals = require(script.Parent.Parent.Combat.Rivals)

local Bridge = {}
Bridge.__index = Bridge

local PART_TIMEOUT = 10
local MIN_TIME = 0.1
local HOLD_UNTIL = 0.4
local STALE = 1e-3
local PRIORITY = Enum.AnimationPriority.Action2
local LEAD, FOLLOW = "Right Shoulder", "Left Shoulder"

local running = {}

local function smooth(alpha: number): number
	return alpha * alpha * alpha * (alpha * (alpha * 6 - 15) + 10)
end

local function placed(motor: Motor6D, transform: CFrame): CFrame
	return motor.C0 * transform * motor.C1:Inverse()
end

local function isSame(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < STALE
		and (a.LookVector - b.LookVector).Magnitude < STALE
		and (a.UpVector - b.UpVector).Magnitude < STALE
end

local function motorsOf(model: Model): { Motor6D }
	local motors = {}
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") and item.Part0 and item.Part1 then
			table.insert(motors, item)
		end
	end
	return motors
end

function Bridge.new(model: Model, track: AnimationTrack, length: number)
	local torso = model:FindFirstChild("Torso")
	local self = setmetatable({
		track = track,
		length = length,
		priority = track.Priority,
		lead = torso and torso:FindFirstChild(LEAD),
		follow = torso and torso:FindFirstChild(FOLLOW),
		from = {},
		clip = {},
		written = {},
		elapsed = 0,
	}, Bridge)
	for _, motor in motorsOf(model) do
		self.from[motor] = motor.Transform
	end
	track.Priority = PRIORITY
	return self
end

function Bridge:Finish()
	self.track.Priority = self.priority
end

function Bridge:ReadClip()
	for motor in self.from do
		local written = self.written[motor]
		if not written or not isSame(motor.Transform, written) then
			self.clip[motor] = motor.Transform
		end
	end
end

function Bridge:InHand(pose): CFrame
	return placed(self.lead, pose[self.lead]):ToObjectSpace(placed(self.follow, pose[self.follow]))
end

function Bridge:Begin()
	self.time = math.max(self.length - self.track.TimePosition, MIN_TIME)
	self.offsets = {}
	for motor, from in self.from do
		self.offsets[motor] = {
			Turn = from.Rotation * self.clip[motor].Rotation:Inverse(),
			Shift = from.Position - self.clip[motor].Position,
		}
	end
	if self.lead and self.follow then
		local from, clip = self:InHand(self.from), self:InHand(self.clip)
		self.handOffset = { Turn = from.Rotation * clip.Rotation:Inverse(), Shift = from.Position - clip.Position }
	end
end

function Bridge:Step(deltaTime: number): boolean
	if self.isEased then
		return self.track.IsPlaying and self.track.TimePosition < HOLD_UNTIL
	end

	self:ReadClip()
	if not self.offsets then
		self:Begin()
	else
		self.elapsed += deltaTime
	end
	if self.elapsed >= self.time then
		self.isEased = true
		return true
	end

	local alpha = smooth(self.elapsed / self.time)
	local function ease(offset, clip: CFrame): CFrame
		return offset.Turn:Lerp(CFrame.identity, alpha) * clip.Rotation + clip.Position + offset.Shift * (1 - alpha)
	end
	for motor, offset in self.offsets do
		self.written[motor] = ease(offset, self.clip[motor])
	end
	if self.handOffset then
		local hand = placed(self.lead, self.written[self.lead]) * ease(self.handOffset, self:InHand(self.clip))
		self.written[self.follow] = self.follow.C0:Inverse() * hand * self.follow.C1
	end
	for motor, transform in self.written do
		motor.Transform = transform
	end
	return true
end

local function finish(model: Model)
	local bridge = running[model]
	if bridge then
		running[model] = nil
		bridge:Finish()
	end
end

local function bridgesOf(kitName: string)
	local lengths = {}
	for _, move in Moves.ByIndex do
		if move.Kit == kitName and move.Animation and move.Bridge then
			lengths[Clips.idOf(kitName, move.Animation)] = move.Bridge
		end
	end
	return lengths
end

local function watch(model: Model)
	local humanoid = model:WaitForChild("Humanoid", PART_TIMEOUT)
	local animator = humanoid and humanoid:WaitForChild("Animator", PART_TIMEOUT)
	local kitName = model:GetAttribute("Kit")
	if not animator or not Moves.Has(kitName) then
		return
	end
	local lengths = bridgesOf(kitName :: string)
	animator.AnimationPlayed:Connect(function(track)
		local length = track.Animation and lengths[track.Animation.AnimationId]
		if length then
			finish(model)
			running[model] = Bridge.new(model, track, length)
		end
	end)
	model.Destroying:Once(function()
		finish(model)
	end)
end

function Bridge.start()
	Rivals.each(watch)
	RunService.PreSimulation:Connect(function(deltaTime)
		for model, bridge in running do
			if not model.Parent or not bridge:Step(deltaTime) then
				finish(model)
			end
		end
	end)
end

return Bridge
