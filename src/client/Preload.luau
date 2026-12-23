local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Animations = require(Framework.Config.Animations)
local Effects = require(script.Parent.View.Effects)
local Sounds = require(Framework.Config.Sounds)

local Preload = {}

function Preload.run()
	local items = {}
	for _, group in Animations do
		for _, id in group do
			local animation = Instance.new("Animation")
			animation.AnimationId = `rbxassetid://{id}`
			table.insert(items, animation)
		end
	end
	for _, group in Sounds do
		for _, entry in group do
			local sound = Instance.new("Sound")
			sound.SoundId = entry.Id
			table.insert(items, sound)
		end
	end
	Effects.preload()
	ContentProvider:PreloadAsync(items)
	for _, item in items do
		item:Destroy()
	end
end

return Preload
