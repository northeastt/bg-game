return function(Framework)
	local AirRules = require(Framework.Rules.AirRules)
	local DashRules = require(Framework.Rules.DashRules)
	local FakeArena = require(script.Parent.FakeArena)(Framework)
	local Lunge = require(Framework.Motion.Lunge)
	local Moves = require(Framework.Moves)

	local passed, failures = 0, {}
	local AHEAD = Vector3.new(0, 0, -1)
	local TICK = 1 / 60
	local PINGS = { 0, 0.05, 0.15, 0.25 }
	local STRIKE = "DashForwardStrike"

	local function check(name: string, isRight: boolean, actual: any)
		if isRight then
			passed += 1
		else
			table.insert(failures, `{name}: got {actual}`)
		end
	end

	local function fakeClips(now)
		local clips = { Played = {}, Stopped = {} }
		function clips:Play(name, options)
			local startedAt = now()
			table.insert(self.Played, { Name = name, At = startedAt })
			return setmetatable({}, {
				__index = function()
					return now() - startedAt + (options.From or 0)
				end,
			})
		end
		function clips:Stop(name)
			table.insert(self.Stopped, name)
		end
		return clips
	end

	local function playsOf(clips, name: string)
		local times = {}
		for _, play in clips.Played do
			if play.Name == name then
				table.insert(times, play.At)
			end
		end
		return times
	end

	local function dashAt(options)
		local arena = FakeArena.new({ Seed = options.Seed or 1, Jitter = 0.01 })
		local a = arena:Join({ Ping = options.Ping, Position = Vector3.new(0, 3, 0), Look = AHEAD })
		local b = arena:Join({ Ping = 0.05, Position = Vector3.new(0, 3, -options.Distance), Look = -AHEAD })
		b.Combatant:Block(options.Blocks == true)
		b.Velocity = options.Velocity or Vector3.zero
		arena:Run(1)
		b.Position = Vector3.new(0, 3, -options.Distance)
		b.Velocity = Vector3.zero
		arena:Run(0.6)
		b.Velocity = options.Velocity or Vector3.zero

		local clips = fakeClips(function()
			return arena.time
		end)
		local root = setmetatable({}, {
			__index = function(_, key)
				return if key == "Position" then a.Position else CFrame.lookAlong(a.Position, a.Look)
			end,
		})
		local cleanup = {}
		function cleanup:Add(item)
			return item
		end
		local lunge = Lunge.attach({ Root = root, Clips = clips, Cleanup = cleanup }, a.Combatant)
		local startedAt = arena.time
		local contactAt = nil
		local nearest = math.huge
		a.Combatant.Attacker.Contact:Connect(function()
			contactAt = contactAt or arena.time
			lunge:Finish(false)
			lunge:Land()
		end)
		a.Combatant:Dash("Forward")
		lunge:Begin()
		a.Think = function()
			local elapsed = arena.time - startedAt
			local isGoing = elapsed < 0.653 and not contactAt
			a.Velocity = if isGoing then AHEAD * lunge:SpeedAt(AHEAD, elapsed) else Vector3.zero
			nearest = math.min(nearest, a.Position.Z - b.Position.Z)
		end
		arena:Run(1.2)
		return {
			Arena = arena,
			Dasher = a,
			Strikes = playsOf(clips, STRIKE),
			ContactAt = contactAt,
			StartedAt = startedAt,
			Nearest = nearest,
		}
	end

	local slam = Moves.Kit("Ulquiorra").Downslam
	for _, rising in { 53, 40, 0, -25, -50 } do
		for _, height in { 1.5, 4, 7.2 } do
			local up, highest, atHit, landed = height, height, nil, nil
			local elapsed = 0
			while not landed and elapsed < 1 do
				elapsed += TICK
				up += AirRules.speedAt(slam, rising, elapsed) * TICK
				highest = math.max(highest, up)
				atHit = atHit or (elapsed >= slam.Hits[1].At and up)
				landed = up <= 0 and elapsed
			end
			local name = `downslam from {height} studs at {rising} studs/s`
			check(`{name}: stops rising`, highest - height < 3, highest)
			check(`{name}: lands with the hit`, landed and landed > 0.1 and landed < 0.4, landed)
		end
	end
	check("downslam: hangs, then drops", math.abs(AirRules.speedAt(slam, 53, slam.Hits[1].At) + slam.Air.Fall) < 0.01, "a slow drop")

	for _, ping in PINGS do
		for _, distance in { 5, 10, 17, 26, 38 } do
			for _, blocks in { false, true } do
				local name = `front dash at {ping * 1000} ms, {distance} studs, blocking {blocks}`
				local run = dashAt({ Ping = ping, Distance = distance, Blocks = blocks })
				local entry = run.Arena.log[1]
				check(`{name}: lands`, entry and entry.Outcome == if blocks then "Blocked" else "Hit", entry and entry.Outcome)
				check(`{name}: once`, #run.Arena.log == 1, #run.Arena.log)
				check(`{name}: stays in front`, run.Nearest > 2, run.Nearest)
				check(`{name}: one swing`, #run.Strikes == 1, #run.Strikes)
				local lead = run.ContactAt and run.Strikes[1] and run.ContactAt - run.Strikes[1]
				check(`{name}: swings into the hit`, lead and lead > 0.03 and lead < 0.12, lead)
			end
		end
		for label, velocity in { away = AHEAD * 23, toward = AHEAD * -14, across = Vector3.new(14, 0, 0) } do
			for _, distance in { 8, 20, 30 } do
				local name = `front dash at {ping * 1000} ms, {distance} studs, running {label}`
				local run = dashAt({ Ping = ping, Distance = distance, Velocity = velocity })
				local entry = run.Arena.log[1]
				check(`{name}: fair result`, not entry or entry.Outcome == "Hit", entry and entry.Outcome)
				check(`{name}: at most two swings`, #run.Strikes >= 1 and #run.Strikes <= 2, #run.Strikes)
			end
		end
	end

	do
		local run = dashAt({ Ping = 0.1, Distance = 200 })
		check("front dash at nobody: swings once at the end", #run.Strikes == 1, #run.Strikes)
		local swingAt = run.Strikes[1] and run.Strikes[1] - run.StartedAt
		check("front dash at nobody: swing time", swingAt and swingAt > 0.5 and swingAt < 0.56, swingAt)
		check("front dash at nobody: full distance", math.abs(run.Dasher.Position.Z + 46) < 4, run.Dasher.Position.Z)
	end
	check("approach: free when far", DashRules.approach(60, 40) == 60, DashRules.approach(60, 40))
	check("approach: stops up close", DashRules.approach(60, 2) == 0, DashRules.approach(60, 2))

	return passed, failures
end
