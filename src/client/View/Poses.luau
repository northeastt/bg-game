local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local BridgeTimes = require(Framework.Motion.BridgeTimes)
local Moves = require(Framework.Moves)

local Bridge = require(script.Parent.Bridge)
local Legs = require(script.Parent.Legs)
local Rivals = require(script.Parent.Parent.Combat.Rivals)

local Poses = {}

local PART_TIMEOUT = 10

local posed = {}

local function finishBridge(pose)
	if pose.bridge then
		pose.bridge:Finish()
		pose.bridge = nil
	end
end

local function watch(model: Model)
	local humanoid = model:WaitForChild("Humanoid", PART_TIMEOUT)
	local animator = humanoid and humanoid:WaitForChild("Animator", PART_TIMEOUT)
	local kitName = model:GetAttribute("Kit")
	if not animator or not Moves.Has(kitName) then
		return
	end

	local times = BridgeTimes.of(kitName :: string)
	local swings = Legs.swingsOf(kitName :: string)
	local pose = { history = Bridge.history(model), legs = Legs.new(model), bridge = nil }
	posed[model] = pose
	animator.AnimationPlayed:Connect(function(track)
		local id = track.Animation and track.Animation.AnimationId
		if swings[id] then
			pose.legs:Swing(track)
		end
		if times[id] then
			finishBridge(pose)
			pose.bridge = Bridge.new(model, track, times[id], pose.history)
		end
	end)
	model.Destroying:Once(function()
		finishBridge(pose)
		posed[model] = nil
	end)
end

function Poses.step(deltaTime: number)
	for model, pose in posed do
		if not model.Parent or (pose.bridge and not pose.bridge:Step(deltaTime)) then
			finishBridge(pose)
		end
		Bridge.remember(pose.history, deltaTime)
		if not model:GetAttribute("Ragdolled") then
			pose.legs:Step(deltaTime)
		end
	end
end

function Poses.start()
	Rivals.each(watch)
	RunService.PreSimulation:Connect(Poses.step)
end

return Poses
