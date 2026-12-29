local Framework = script.Parent.Parent
local Animations = require(Framework.Config.Animations)

local Clips = {}
Clips.__index = Clips

local DEFAULT = "Default"
local LEAST_STOP = 0.01

function Clips.idOf(style: string, name: string): string?
	local styled = Animations[style]
	local id = (styled and styled[name]) or Animations[DEFAULT][name]
	return id and `rbxassetid://{id}`
end

function Clips.nameOf(style: string, animationId: string): string?
	local id = tonumber(string.match(animationId, "%d+$"))
	for _, group in { Animations[style] or {}, Animations[DEFAULT] } do
		for name, value in group do
			if value == id then
				return name
			end
		end
	end
	return nil
end

function Clips.new(animator: Animator, style: string)
	return setmetatable({ Animator = animator, Style = style, tracks = {} }, Clips)
end

function Clips:Get(name: string): AnimationTrack?
	local track = self.tracks[name]
	if track == nil then
		local id = Clips.idOf(self.Style, name)
		track = false
		if id then
			local animation = Instance.new("Animation")
			animation.Name = name
			animation.AnimationId = id
			track = self.Animator:LoadAnimation(animation)
		end
		self.tracks[name] = track
	end
	return track or nil
end

function Clips:Play(name: string, options): AnimationTrack?
	local track = self:Get(name)
	if not track then
		return nil
	end
	track.Priority = options.Priority or Enum.AnimationPriority.Action
	if options.Looped ~= nil then
		track.Looped = options.Looped
	end
	track:Play(options.Fade or 0.1, options.Weight or 1, options.Speed or 1)
	if options.From and options.From > 0 then
		track.TimePosition = options.From
	end
	return track
end

function Clips:Stop(name: string, fade: number?)
	local track = self.tracks[name]
	if track then
		track:Stop(math.max(fade or 0.1, LEAST_STOP))
	end
end

return Clips
