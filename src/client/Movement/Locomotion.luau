local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Config = require(Framework.Config.Movement)
local Curves = require(Framework.Rules.Curves)
local Gate = require(Framework.Rules.Gate)
local JumpFatigue = require(Framework.Rules.JumpFatigue)
local Mover = require(Framework.Motion.Mover)
local MoveRules = require(Framework.Rules.MoveRules)
local Signal = require(Framework.Packages.Signal)
local Facing = require(script.Parent.Facing)

local Locomotion = {}
Locomotion.__index = Locomotion

local MOVING_SPEED = 0.5

local function set(instance: Instance, property: string, value: any)
	if (instance :: any)[property] ~= value then
		(instance :: any)[property] = value
	end
end

local function replaceDefaultAnimate(character)
	local animate = character.Model:FindFirstChild("Animate")
	if not animate or not character.Clips:Get("Idle") then
		return
	end
	animate.Enabled = false
	for _, track in character.Clips.Animator:GetPlayingAnimationTracks() do
		track:Stop(0)
	end
end

function Locomotion.new(character, fighter)
	local self = setmetatable({
		Input = Vector2.zero,
		Sprinting = false,
		Airborne = false,
		State = nil,
		StateChanged = Signal.new(),
		Landed = Signal.new(),
		character = character,
		fighter = fighter,
		fatigue = JumpFatigue.new(),
		fallSpeed = 0,
		lean = 0,
		canJump = true,
		restJoint = character.RootJoint and character.RootJoint.C0,
	}, Locomotion)

	character.Humanoid.UseJumpPower = false
	character.Humanoid.JumpHeight = Config.Jump.Height
	replaceDefaultAnimate(character)

	character.Cleanup:Add(character.Humanoid.StateChanged:Connect(function(_, state)
		if state == Enum.HumanoidStateType.Jumping then
			self:OnJump()
		elseif state == Enum.HumanoidStateType.Landed then
			self:OnLand()
		end
	end))
	return self
end

function Locomotion:Step(deltaTime: number)
	local character = self.character
	local humanoid = character.Humanoid
	local root = character.Root
	local status = character.Status

	self:CapJump()
	local velocity = root.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local moveDirection = humanoid.MoveDirection
	local cameraLook = workspace.CurrentCamera.CFrame.LookVector

	self.Input = MoveRules.toCameraFrame(moveDirection, cameraLook)
	self.Airborne = humanoid.FloorMaterial == Enum.Material.Air
	self.Sprinting = MoveRules.wantsSprint(self.Input, humanoid.WalkSpeed, status)
	if self.Airborne then
		self.fallSpeed = velocity.Y
	end

	local facing = moveDirection:Dot(root.CFrame.LookVector)
	set(humanoid, "WalkSpeed", MoveRules.walkSpeed(self.Sprinting, facing, status))
	set(humanoid, "AutoRotate", MoveRules.canTurn(status, Facing.isCameraLed()))
	self:SetCanJump((Gate.check(self.fighter, "Jump", workspace:GetServerTimeNow())))

	local isMoving = moveDirection.Magnitude > 0 or flatSpeed > MOVING_SPEED
	self:Animate(MoveRules.state(self.Airborne, isMoving, self.Sprinting), flatSpeed)
	self:Lean(deltaTime, velocity)
end

function Locomotion:SetCanJump(canJump: boolean)
	if canJump ~= self.canJump then
		self.canJump = canJump
		self.character.Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, canJump)
	end
end

function Locomotion:Animate(state: string, flatSpeed: number)
	local character = self.character
	if state ~= self.State then
		if self.track then
			self.track:Stop(Config.StateFade)
		end
		self.State = state
		self.track = character.Clips:Play(state, {
			Fade = Config.StateFade,
			Looped = true,
			Priority = if state == "Idle"
				then Enum.AnimationPriority.Idle
				else Enum.AnimationPriority.Movement,
		})
		self.StateChanged:Fire(state, self.track)
	end
	if self.track and not character.Status:Has("JustJumped") then
		self.track:AdjustSpeed(MoveRules.clipSpeed(state, flatSpeed))
	end
end

function Locomotion:Lean(deltaTime: number, velocity: Vector3)
	local joint = self.character.RootJoint
	if not joint then
		return
	end
	local target = 0
	if not self.character.Status:Has("NoLean", "Ragdolled") then
		target = MoveRules.lean(velocity:Dot(self.character.Root.CFrame.RightVector))
	end
	self.lean = math.lerp(self.lean, target, Curves.approach(Config.LeanRate, deltaTime))
	joint.C0 = self.restJoint * CFrame.Angles(0, self.lean, 0)
end

function Locomotion:CapJump()
	local jump = self.jump
	if not jump then
		return
	end
	local character = self.character
	if os.clock() - jump.StartedAt > Config.Jump.CapTime or character.Status:Has("Ragdolled", "Stunned") then
		self.jump = nil
		return
	end
	local root = character.Root
	local velocity = root.AssemblyLinearVelocity
	local rise = MoveRules.capRise(velocity.Y, jump.Speed)
	if rise ~= velocity.Y and not Mover.Get(root) then
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, rise, velocity.Z)
	end
end

function Locomotion:OnJump()
	local character = self.character
	self.jump = {
		StartedAt = os.clock(),
		Speed = MoveRules.jumpSpeed(character.Humanoid.JumpHeight, workspace.Gravity),
	}
	local height, lockTime = self.fatigue:Jumped(os.clock())
	character.Humanoid.JumpHeight = height
	if lockTime then
		character.Status:Add("NoJump", lockTime)
	end
	if character.Status:Has("QuietJump") then
		return
	end

	character.Status:Add("JustJumped", Config.Jump.MarkTime)
	if self.State == "Run" and self.track then
		self.track:AdjustSpeed(Config.Jump.RunClipSpeed)
	else
		character.Clips:Play("Jump", { Priority = Enum.AnimationPriority.Movement })
	end
end

function Locomotion:OnLand()
	local character = self.character
	character.Clips:Stop("Jump")
	if not character.Status:Has("NoSprint", "Skill", "Dashing", "VaultCooldown") then
		local landing = MoveRules.landing(self.fallSpeed)
		character.Clips:Play(landing.Clip, {
			Fade = landing.Fade,
			Weight = landing.Weight,
			Speed = landing.Speed,
		})
	end
	self.Landed:Fire(self.fallSpeed)
	self.fallSpeed = 0
end

return Locomotion
