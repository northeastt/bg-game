local RunService = game:GetService("RunService")

local Recorder = {}

local LONG_FRAME = 1 / 30
local MAX_COMBO_GAP = 1

local function now(): number
	return workspace:GetServerTimeNow()
end

local function describe(values: { number }): string
	if #values == 0 then
		return "none"
	end
	local total, worst = 0, 0
	for _, value in values do
		total += value
		worst = math.max(worst, value)
	end
	return string.format("average %.0f ms, worst %.0f ms, %d times", total / #values * 1000, worst * 1000, #values)
end

local function fresh()
	return {
		StartDelays = {},
		Gaps = {},
		ReplyTimes = {},
		Refusals = {},
		Corrections = {},
		Held = 0,
		HeldHits = 0,
		Hits = 0,
		LongFrames = {},
	}
end

local function report(log)
	print("Combat report")
	print("  Extra wait before a swing: " .. describe(log.StartDelays))
	print("  Time between swings: " .. describe(log.Gaps))
	print("  Server reply after contact: " .. describe(log.ReplyTimes))
	print("  Frames over 33 ms: " .. describe(log.LongFrames))
	print(`  Hits shown early: {log.Hits}, changed by the server: {#log.Corrections}`)
	for _, line in log.Corrections do
		print("    " .. line)
	end
	print(`  Hits held back in trades: {log.Held}, landed after all: {log.HeldHits}`)
	print(`  Actions refused by the server: {#log.Refusals}`)
	for _, line in log.Refusals do
		print("    " .. line)
	end
end

function Recorder.attach(character, combatant, input)
	local cleanup = character.Cleanup
	local attacker = combatant.Attacker
	local log = fresh()
	local pressedAt = 0
	local last = nil

	cleanup:Add(input:OnPressed("Attack", function()
		pressedAt = now()
	end))
	cleanup:Add(attacker.Started:Connect(function(swing)
		local opensAt = if last then last.StartedAt + (last.Move.Opens.Attack or 0) else 0
		local isCombo = last ~= nil and swing.StartedAt - last.StartedAt < MAX_COMBO_GAP
		if swing.Move ~= combatant.Fighter.Kit.DashStrike then
			local allowedAt = if isCombo then math.max(opensAt, pressedAt) else pressedAt
			table.insert(log.StartDelays, math.max(0, now() - allowedAt))
			if isCombo then
				table.insert(log.Gaps, swing.StartedAt - last.StartedAt)
			end
		end
		last = swing
	end))
	cleanup:Add(attacker.Contact:Connect(function(_, strikes)
		for _, strike in strikes do
			if strike.IsHeld then
				log.Held += 1
			else
				log.Hits += 1
			end
		end
	end))
	cleanup:Add(attacker.Released:Connect(function(_, strike)
		log.HeldHits += if strike.Outcome == "Hit" then 1 else 0
	end))
	cleanup:Add(attacker.Corrected:Connect(function(claim, strike)
		if strike.IsHeld then
			return
		end
		table.insert(log.Corrections, `{claim.Swing.Move.Name}: {strike.Guess} became {strike.Outcome}`)
	end))
	cleanup:Add(combatant.Landed:Connect(function(message)
		for _, claim in attacker.claims do
			if claim.Swing.Id == message.Id and claim.Hit == message.Hit then
				table.insert(log.ReplyTimes, now() - claim.ContactAt)
			end
		end
	end))
	cleanup:Add(combatant.Refused:Connect(function(message)
		table.insert(log.Refusals, `{message.Action}: {message.Reason}`)
	end))
	cleanup:Add(RunService.Heartbeat:Connect(function(deltaTime)
		if deltaTime > LONG_FRAME then
			table.insert(log.LongFrames, deltaTime)
		end
	end))
	cleanup:Add(input:OnPressed("Report", function()
		report(log)
		log = fresh()
	end))
end

return Recorder
