local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Clips = require(Framework.Motion.Clips)
local Impact = require(Framework.Rules.Impact)
local Moves = require(Framework.Moves)
local Packets = require(Framework.Net.Packets)

local Impacts = require(script.Parent.Impacts)
local Rivals = require(script.Parent.Parent.Combat.Rivals)
local Slams = require(script.Parent.Slams)
local Sounds = require(script.Parent.Sounds)

local Onlooker = {}

local PART_TIMEOUT = 10
local CLIP_SOUNDS = {
	DashLeft = "SideDash",
	DashRight = "SideDash",
	DashBack = "BackDash",
	DashForward = "FrontDash",
	Block = "BlockStart",
}

local watched = {}

local function movesByClip(kit)
	local byClip = {}
	for _, move in Moves.ByIndex do
		if move.Kit == kit.Name and move.Animation then
			byClip[move.Animation] = move
		end
	end
	return byClip
end

local function watch(player: Player, model: Model)
	if watched[model] then
		return
	end
	watched[model] = true
	model.Destroying:Once(function()
		watched[model] = nil
	end)

	local humanoid = model:WaitForChild("Humanoid", PART_TIMEOUT)
	local animator = humanoid and humanoid:WaitForChild("Animator", PART_TIMEOUT)
	local root = model:WaitForChild("HumanoidRootPart", PART_TIMEOUT)
	local kitName = model:GetAttribute("Kit")
	if not animator or not root or not Moves.Has(kitName) then
		return
	end

	local byClip = movesByClip(Moves.Kit(kitName :: string))
	animator.AnimationPlayed:Connect(function(track)
		if model == player.Character or not track.Animation then
			return
		end
		local clip = Clips.nameOf(kitName :: string, track.Animation.AnimationId)
		if clip and byClip[clip] then
			local function isGoing()
				return track.IsPlaying
			end
			Sounds.whoosh(byClip[clip], root, track.TimePosition, isGoing)
			Slams.follow(byClip[clip], model, track.TimePosition, isGoing)
		elseif clip and CLIP_SOUNDS[clip] then
			Sounds.play(CLIP_SOUNDS[clip], kitName :: string, root)
		end
	end)
end

local function onShow(message)
	local move = Moves.ByIndex[message.Move]
	local hit = move and move.Hits[message.Hit]
	local target = Rivals.find(message.Target)
	if hit and target then
		local variant = Impact.variant(hit, message.IsClose)
		Impacts.show(Rivals.find(message.By), target, variant, message.Outcome)
	end
end

function Onlooker.start(player: Player)
	Packets.Show.listen(onShow)
	Rivals.each(function(model)
		watch(player, model)
	end)
end

return Onlooker
