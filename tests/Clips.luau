local AnimationClipProvider = game:GetService("AnimationClipProvider")

local HALF_FRAME = 0.009

return function(Framework)
	local Animations = require(Framework.Config.Animations)
	local BridgeTimes = require(Framework.Motion.BridgeTimes)
	local Clips = require(Framework.Motion.Clips)
	local Moves = require(Framework.Moves)

	local passed, failures = 0, {}
	local eventsOf = {}

	local function check(name: string, isRight: boolean, problem: string)
		if isRight then
			passed += 1
		else
			table.insert(failures, `{name}: {problem}`)
		end
	end

	local function eventsIn(clip)
		local events = { Swing = {}, Hit = {} }
		for _, keyframe in clip:GetKeyframes() do
			for _, marker in keyframe:GetMarkers() do
				if events[marker.Name] then
					table.insert(events[marker.Name], keyframe.Time)
				end
			end
		end
		table.sort(events.Swing)
		table.sort(events.Hit)
		return events
	end

	for style, group in Animations do
		for name, id in group do
			local contentId = `rbxassetid://{id}`
			local isLoaded, clip = pcall(function()
				return AnimationClipProvider:GetAnimationClipAsync(contentId)
			end)
			check(`{style} {name}`, isLoaded, "does not load in this place")
			if isLoaded and clip:IsA("KeyframeSequence") then
				eventsOf[contentId] = eventsIn(clip)
			end
		end
	end

	for _, move in Moves.ByIndex do
		local events = move.Animation and eventsOf[Clips.idOf(move.Kit, move.Animation)]
		if not events then
			continue
		end
		local name = `{move.Kit} {move.Name}`
		check(name, #events.Hit == #move.Hits, `{#events.Hit} Hit events for {#move.Hits} hits`)
		for index, hit in move.Hits do
			local at = events.Hit[index] or math.huge
			check(name, math.abs(at - hit.At) <= HALF_FRAME, `hit {index} is at {hit.At}, its event is at {at}`)
		end
		if move.Whoosh then
			local swingAt = move.Hits[1].At - move.Whoosh.Lead
			local at = events.Swing[1] or math.huge
			check(name, math.abs(at - swingAt) <= HALF_FRAME, `the whoosh is at {swingAt}, the Swing event is at {at}`)
		end
	end

	for _, kitName in Moves.Names() do
		local worked, times = pcall(BridgeTimes.of, kitName)
		check(`{kitName} bridges`, worked, tostring(times))
		for _, move in if worked then Moves.Kit(kitName).Attack else {} do
			local id = Clips.idOf(kitName, move.Animation)
			check(`{kitName} {move.Name} bridge`, not id or (times[id] and times[id].Time) == move.Bridge, "is not used")
		end
	end

	return passed, failures
end
