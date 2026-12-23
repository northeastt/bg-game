local Mover = {}

local Handle = {}
Handle.__index = Handle

local active = {}

local function attachmentFor(root: BasePart): Attachment
	local attachment = root:FindFirstChild("MoverAttachment")
	if not attachment then
		attachment = Instance.new("Attachment")
		attachment.Name = "MoverAttachment"
		attachment.Parent = root
	end
	return attachment :: Attachment
end

function Handle:SetVelocity(velocity: Vector3)
	if self.Active then
		self.force.VectorVelocity = velocity
	end
end

function Handle:Stop(reason: string?)
	if not self.Active then
		return
	end
	self.Active = false
	if active[self.root] == self then
		active[self.root] = nil
	end
	self.force:Destroy()
	if self.onStop then
		self.onStop(reason or "Stopped")
	end
end

function Mover.Start(root: BasePart, options)
	Mover.Stop(root, "Replaced")

	local force = Instance.new("LinearVelocity")
	force.Name = "Mover"
	force.Attachment0 = attachmentFor(root)
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	force.MaxAxesForce = options.Force
	force.VectorVelocity = options.Velocity
	force.Parent = root

	local handle = setmetatable({
		Active = true,
		root = root,
		force = force,
		onStop = options.OnStop,
	}, Handle)
	active[root] = handle

	if options.Duration then
		task.delay(options.Duration, function()
			handle:Stop("Finished")
		end)
	end
	return handle
end

function Mover.Get(root: BasePart)
	return active[root]
end

function Mover.Stop(root: BasePart, reason: string?)
	local handle = active[root]
	if handle then
		handle:Stop(reason)
	end
end

function Mover.Sequence(root: BasePart, phases, onFinish: (() -> ())?)
	local function run(index: number)
		local phase = phases[index]
		if not phase then
			if onFinish then
				onFinish()
			end
			return
		end
		Mover.Start(root, {
			Velocity = phase.Velocity,
			Force = phase.Force,
			Duration = phase.Duration,
			OnStop = function(reason)
				if reason == "Finished" then
					run(index + 1)
				end
			end,
		})
	end
	run(1)
end

return Mover
