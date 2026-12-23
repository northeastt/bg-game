local Timeline = {}

local RANK = { Whiff = 0, Blocked = 1, Hit = 2 }

function Timeline.start(id: number, move, startedAt: number)
	local opens = {}
	for action, delay in move.Opens do
		opens[action] = startedAt + delay
	end
	return {
		Id = id,
		Move = move,
		StartedAt = startedAt,
		EndsAt = startedAt + move.Length,
		Opens = opens,
		Outcome = "Whiff",
		NextHit = 1,
	}
end

function Timeline.window(swing, index: number): (number, number)
	local hit = swing.Move.Hits[index]
	return swing.StartedAt + hit.At, swing.StartedAt + (hit.Until or hit.At)
end

function Timeline.better(outcome: string, other: string): string
	return if (RANK[other] or 0) > (RANK[outcome] or 0) then other else outcome
end

function Timeline.finish(fighter, swing, contactAt: number, knownAt: number)
	local status = fighter.Status
	local move = swing.Move
	for name, times in { Endlag = move.Endlag, Stumble = move.Stumble or {} } do
		status:Undo(swing.Id, name)
		local endsAt = contactAt + (times[swing.Outcome] or 0)
		if endsAt > knownAt then
			status:Span(name, knownAt, endsAt, nil, swing.Id)
		end
	end
	if move.EndsOnContact and swing.Outcome ~= "Whiff" then
		table.clear(swing.Opens)
		swing.EndsAt = contactAt + (move.Endlag[swing.Outcome] or 0)
		status:Cut("Dashing", contactAt)
	end
end

function Timeline.cancel(fighter, swing, at: number)
	table.clear(swing.Opens)
	swing.EndsAt = at
	swing.CancelledAt = at
	fighter.Status:Cut("Dashing", at)
end

return Timeline
