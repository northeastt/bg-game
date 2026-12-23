local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Clips = require(Framework.Motion.Clips)
local View = require(Framework.Config.View).React

local Reactions = {}

local HANDOFF_TIME = 1

local clipsOf = {}

local function clipsFor(model: Model)
	local clips = clipsOf[model]
	if clips then
		return clips
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	clips = Clips.new(animator, model:GetAttribute("Kit") :: string)
	clipsOf[model] = clips
	model.Destroying:Once(function()
		clipsOf[model] = nil
	end)
	return clips
end

function Reactions.play(model: Model, name: string): () -> ()
	local clips = clipsFor(model)
	local track = clips and clips:Play(name, View)
	if not track then
		return function() end
	end

	local id = Clips.idOf(clips.Style, name)
	local handoff
	handoff = clips.Animator.AnimationPlayed:Connect(function(real)
		if real == track or not real.Animation or real.Animation.AnimationId ~= id then
			return
		end
		handoff:Disconnect()
		if track.IsPlaying then
			real.TimePosition = track.TimePosition
			track:Stop(View.HandoffFade)
		else
			real:Stop(0)
		end
	end)
	task.delay(HANDOFF_TIME, function()
		handoff:Disconnect()
	end)
	return function()
		handoff:Disconnect()
		track:Stop(View.StopFade)
	end
end

return Reactions
