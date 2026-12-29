local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local BridgeTimes = require(Framework.Motion.BridgeTimes)
local Moves = require(Framework.Moves)

local Rivals = require(script.Parent.Parent.Combat.Rivals)

local Bridge = {}
Bridge.__index = Bridge

local PART_TIMEOUT = 10
local MIN_TIME = 0.1
local HOLD_UNTIL = 0.4
local STALE = 1e-3
local MAX_TURN = 14
local MAX_SHIFT = 14
local PRIORITY = Enum.AnimationPriority.Action2
local LEAD, FOLLOW = "Right Shoulder", "Left Shoulder"
local HIPS = { ["Right Hip"] = true, ["Left Hip"] = true }

local running = {}
local histories = {}

local function smooth(alpha: number): number
	return alpha * alpha * alpha * (alpha * (alpha * 6 - 15) + 10)
end

local function carry(alpha: number): number
	return alpha * (1 - alpha) ^ 3 * (1 + 3 * alpha)
end

local function capped(vector: Vector3, most: number): Vector3
	return if vector.Magnitude > most then vector.Unit * most else vector
end

local function turnOf(rotation: CFrame): Vector3
	local axis, angle = rotation:ToAxisAngle()
	return axis * angle
end

local function rotationOf(turn: Vector3): CFrame
	local angle = turn.Magnitude
	return if angle < 1e-5 then CFrame.identity else CFrame.fromAxisAngle(turn / angle, angle)
end

local function gap(from: CFrame, before: CFrame, clip: CFrame, deltaTime: number)
	local inverse = clip.Rotation:Inverse()
	local turn = turnOf(from.Rotation * inverse)
	local last = turnOf(before.Rotation * inverse)
	if (turn - last).Magnitude > math.pi then
		last -= last.Unit * 2 * math.pi
	end
	return {
		Turn = turn,
		Shift = from.Position - clip.Position,
		TurnSpeed = capped((turn - last) / deltaTime, MAX_TURN),
		ShiftSpeed = capped((from.Position - before.Position) / deltaTime, MAX_SHIFT),
	}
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
		if item:IsA("Motor6D") and item.Part0 and item.Part1 and not HIPS[item.Name] then
			table.insert(motors, item)
		end
	end
	return motors
end

function Bridge.history(model: Model)
	return { motors = motorsOf(model), now = {}, before = {}, deltaTime = 0 }
end

function Bridge.remember(history, deltaTime: number)
	history.now, history.before = history.before, history.now
	history.deltaTime = deltaTime
	for _, motor in history.motors do
		history.now[motor] = motor.Transform
	end
end

function Bridge.new(model: Model, track: AnimationTrack, length: number, history, isOneHanded: boolean?)
	local torso = model:FindFirstChild("Torso")
	local self = setmetatable({
		track = track,
		length = length,
		priority = track.Priority,
		lead = torso and torso:FindFirstChild(LEAD),
		follow = if isOneHanded then nil else torso and torso:FindFirstChild(FOLLOW),
		from = {},
		before = if history then table.clone(history.before) else {},
		beforeTime = if history then history.deltaTime else 0,
		clip = {},
		written = {},
		elapsed = 0,
	}, Bridge)
	for _, motor in motorsOf(model) do
		self.from[motor] = history and history.now[motor] or motor.Transform
		self.before[motor] = self.before[motor] or self.from[motor]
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

function Bridge:Begin(deltaTime: number)
	self.elapsed = deltaTime
	self.time = math.max(self.length - self.track.TimePosition, MIN_TIME) + deltaTime
	self.offsets = {}
	local beforeTime = math.max(self.beforeTime, STALE)
	for motor, from in self.from do
		self.offsets[motor] = gap(from, self.before[motor], self.clip[motor], beforeTime)
	end
	if self.lead and self.follow then
		self.handOffset = gap(self:InHand(self.from), self:InHand(self.before), self:InHand(self.clip), beforeTime)
	end
end

function Bridge:Step(deltaTime: number): boolean
	if self.isEased then
		return self.track.IsPlaying and self.track.TimePosition < HOLD_UNTIL
	end

	self:ReadClip()
	if not self.offsets then
		self:Begin(deltaTime)
	else
		self.elapsed += deltaTime
	end
	if self.elapsed >= self.time then
		self.isEased = true
		return true
	end

	local alpha = self.elapsed / self.time
	local left, carried = 1 - smooth(alpha), carry(alpha) * self.time
	local function ease(offset, clip: CFrame): CFrame
		local turn = offset.Turn * left + offset.TurnSpeed * carried
		local shift = offset.Shift * left + offset.ShiftSpeed * carried
		return rotationOf(turn) * clip.Rotation + clip.Position + shift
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

local function watch(model: Model)
	local humanoid = model:WaitForChild("Humanoid", PART_TIMEOUT)
	local animator = humanoid and humanoid:WaitForChild("Animator", PART_TIMEOUT)
	local kitName = model:GetAttribute("Kit")
	if not animator or not Moves.Has(kitName) then
		return
	end
	local bridges = BridgeTimes.of(kitName :: string)
	if not next(bridges) then
		return
	end
	histories[model] = Bridge.history(model)
	animator.AnimationPlayed:Connect(function(track)
		local bridge = track.Animation and bridges[track.Animation.AnimationId]
		if bridge then
			finish(model)
			running[model] = Bridge.new(model, track, bridge.Time, histories[model], bridge.IsOneHanded)
		end
	end)
	model.Destroying:Once(function()
		finish(model)
		histories[model] = nil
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
		for _, history in histories do
			Bridge.remember(history, deltaTime)
		end
	end)
end

return Bridge
