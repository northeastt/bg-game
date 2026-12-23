local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local MapCast = require(Framework.Util.MapCast)

local Footsteps = {}

local PROBE = Vector3.new(0, -6, 0)
local LOUDNESS = { Walk = 0.75, Run = 1.125 }
local PITCH = NumberRange.new(0.95, 1.05)
local SHARED_MATERIALS = { WoodPlanks = "Wood" }

local random = Random.new()

local function findSounds(material: Enum.Material): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local sounds = assets and assets:FindFirstChild("Sounds")
	local footsteps = sounds and sounds:FindFirstChild("Footsteps")
	if not footsteps then
		return nil
	end
	local name = SHARED_MATERIALS[material.Name] or material.Name
	return footsteps:FindFirstChild(name) or footsteps:FindFirstChild("Default")
end

local function playRandom(folder: Instance, loudness: number)
	local choices = folder:GetChildren()
	if #choices == 0 then
		return
	end
	local sound = choices[random:NextInteger(1, #choices)]:Clone()
	sound.Volume *= loudness
	sound.PlaybackSpeed *= random:NextNumber(PITCH.Min, PITCH.Max)
	sound.PlayOnRemove = true
	sound.Parent = SoundService
	sound:Destroy()
end

function Footsteps.new(character, locomotion)
	local markers = {}
	local cast = MapCast.params(character.Model)

	local function step(state: string)
		if character.Status:Has("Skill", "Dashing", "Ragdolled") then
			return
		end
		local ground = workspace:Raycast(character.Root.Position, PROBE, cast)
		local sounds = ground and findSounds(ground.Material)
		if sounds then
			playRandom(sounds, LOUDNESS[state])
		end
	end

	local function clear()
		for _, connection in markers do
			connection:Disconnect()
		end
		table.clear(markers)
	end

	character.Cleanup:Add(clear)
	character.Cleanup:Add(locomotion.StateChanged:Connect(function(state, track)
		clear()
		if not track or not LOUDNESS[state] then
			return
		end
		for _, foot in { "Left", "Right" } do
			table.insert(markers, track:GetMarkerReachedSignal(foot):Connect(function()
				step(state)
			end))
		end
	end))
end

return Footsteps
