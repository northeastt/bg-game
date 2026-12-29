local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Body = require(Framework.Motion.Body)
local Combatant = require(Framework.Combat.Combatant)
local Fighter = require(Framework.Combat.Fighter)
local MapCast = require(Framework.Util.MapCast)
local Moves = require(Framework.Moves)

local Client = script.Parent
local Controls = require(Client.Controls)
local DashInput = require(Client.Movement.DashInput)
local Footsteps = require(Client.Movement.Footsteps)
local HeadCamera = require(Client.View.HeadCamera)
local HitView = require(Client.View.HitView)
local HitboxView = require(Client.Debug.HitboxView)
local Link = require(Client.Combat.Link)
local LockOn = require(Client.Movement.LockOn)
local Locomotion = require(Client.Movement.Locomotion)
local Parkour = require(Client.Movement.Parkour)
local Recorder = require(Client.Debug.Recorder)
local Rivals = require(Client.Combat.Rivals)
local Shake = require(Client.View.Shake)
local SwingView = require(Client.View.SwingView)

local Session = {}
Session.__index = Session

local GROUND_PROBE = -Vector3.yAxis * 20

local function serverTime(): number
	return workspace:GetServerTimeNow()
end

local function worldOf(model: Model, input)
	local id = model:GetAttribute("FighterId") :: number
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local cast = MapCast.params(model)
	return {
		Body = function()
			local ground = workspace:Raycast(root.Position, GROUND_PROBE, cast)
			return {
				Position = root.Position,
				Look = root.CFrame.LookVector,
				Height = if ground then ground.Distance else GROUND_PROBE.Magnitude,
				IsJumpHeld = input:IsHeld("Jump"),
			}
		end,
		Others = function()
			return Rivals.others(id)
		end,
	}
end

function Session.new(model: Model, input)
	local id = model:GetAttribute("FighterId") :: number
	local kit = Moves.Kit(model:GetAttribute("Kit") :: string)
	local combatant = Combatant.new(Fighter.new(id, kit, serverTime), {
		Now = serverTime,
		Send = Link.send,
		World = worldOf(model, input),
	})

	local dashInput
	local character = Body.new(model, combatant, {
		Now = serverTime,
		HeadingFor = function(direction, current)
			return dashInput:HeadingFor(direction, current)
		end,
	})
	local locomotion = Locomotion.new(character, combatant.Fighter)
	dashInput = DashInput.new(character, combatant, locomotion)

	local lockOn = LockOn.new(character, id)
	local shake = Shake.new()
	HeadCamera.attach(character, shake)
	Footsteps.new(character, locomotion)
	Parkour.new(character, locomotion, function()
		return input:IsHeld("Jump")
	end)
	SwingView.attach(character, combatant, shake)
	HitView.attach(character, combatant, shake)
	Controls.attach(character.Cleanup, input, {
		Combatant = combatant,
		DashInput = dashInput,
		LockOn = lockOn,
	})
	if RunService:IsStudio() then
		Recorder.attach(character, combatant, input)
		HitboxView.attach(character, combatant, input)
	end

	character.Cleanup:Add(Link.bind(function(kind, message)
		combatant:Receive(kind, message)
	end))
	character.Cleanup:Add(RunService.PreAnimation:Connect(function(deltaTime)
		dashInput:Step()
		combatant:Step()
		locomotion:Step(deltaTime)
	end))

	return setmetatable({ Character = character, Combatant = combatant, LockOn = lockOn }, Session)
end

function Session:Destroy()
	self.Character:Destroy()
end

return Session
