local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Config = require(Framework.Config.Sounds)
local Range = require(Framework.Config.View).SoundDistance

local Sounds = {}

local LIFETIME = 6

function Sounds.play(name: string, style: string?, at: Instance)
	local styled = style and Config[style]
	local entry = (styled and styled[name]) or Config.Default[name]
	if not entry then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = entry.Id
	sound.Volume = entry.Volume
	sound.PlaybackSpeed = entry.Pitch
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = Range.Min
	sound.RollOffMaxDistance = Range.Max
	sound.Parent = at
	sound:Play()
	Debris:AddItem(sound, LIFETIME)
end

function Sounds.whoosh(move, at: Instance, elapsed: number, isGoing: () -> boolean)
	local whoosh = move.Whoosh
	if not whoosh then
		return
	end
	task.delay(math.max(0, move.Hits[1].At - whoosh.Lead - elapsed), function()
		if isGoing() then
			Sounds.play(whoosh.Sound, move.Kit, at)
		end
	end)
end

return Sounds
