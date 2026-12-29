return function(Framework)
	local FakeArena = require(script.Parent.FakeArena)(Framework)
	local Moves = require(Framework.Moves)
	local Schema = require(Framework.Moves.Schema)

	local passed, failures = 0, {}
	local AHEAD = Vector3.new(0, 0, -1)
	local PINGS = { 0, 0.05, 0.15, 0.25 }

	local KIT = Moves.Kit("Ulquiorra")
	local FIRST, LAST = KIT.Attack[1], KIT.Attack[4]
	local CONTACT = FIRST.Hits[1].At

	local function check(name: string, actual: any, expected: any)
		if actual == expected then
			passed += 1
		else
			table.insert(failures, `{name}: expected {expected}, got {actual}`)
		end
	end

	local function count(list, test): number
		local total = 0
		for _, item in list do
			if test(item) then
				total += 1
			end
		end
		return total
	end

	local function refusals(player): string
		local reasons = {}
		for _, item in player.Inbox do
			if item.Kind == "Refused" then
				table.insert(reasons, item.Message.Reason)
			end
		end
		return table.concat(reasons, " ")
	end

	local function outcomes(arena, id: number): string
		local names = {}
		for _, entry in arena.log do
			if entry.By == id then
				table.insert(names, entry.Outcome)
			end
		end
		return table.concat(names, " ")
	end

	local function duel(options)
		local arena = FakeArena.new({ Seed = options.Seed, Jitter = options.Jitter or 0.01 })
		local a = arena:Join({ Ping = options.PingA, Position = Vector3.new(0, 3, 0), Look = AHEAD, Kit = options.KitA })
		local b = arena:Join({ Ping = options.PingB, Position = Vector3.new(0, 3, -5), Look = -AHEAD, Kit = options.KitB })
		arena:Run(1)
		return arena, a, b
	end

	local function watchHits(player)
		local seen = { Shown = 0, Fake = 0, Held = 0, HeldHits = 0 }
		local attacker = player.Combatant.Attacker
		attacker.Contact:Connect(function(_, strikes)
			for _, strike in strikes do
				if strike.Guess == "Hit" then
					local key = if strike.IsHeld then "Held" else "Shown"
					seen[key] += 1
				end
			end
		end)
		attacker.Corrected:Connect(function(_, strike)
			seen.Fake += if strike.Guess == "Hit" and not strike.IsHeld then 1 else 0
		end)
		attacker.Released:Connect(function(_, strike)
			seen.HeldHits += if strike.Outcome == "Hit" then 1 else 0
		end)
		return seen
	end

	local function agree(name: string, arena, players)
		arena:Run(3.5)
		for _, player in players do
			local lost = 1000 - player.Health
			local taken = 0
			for _, item in player.Inbox do
				if item.Kind == "Struck" and item.Message.Outcome == "Hit" then
					taken += 1
				end
			end
			local landed = count(arena.log, function(entry)
				return entry.Target == player.Id and entry.Outcome == "Hit"
			end)
			check(`{name}: player {player.Id} heard every hit`, taken, landed)
			check(`{name}: player {player.Id} damage matches`, lost > 0, landed > 0)
			for _, status in { "Stunned", "Ragdolled", "Blocking", "Attacking", "Dashing" } do
				local mine = player.Combatant.Fighter.Status:Has(status)
				check(`{name}: player {player.Id} {status} agrees`, mine, player.Real.Status:Has(status))
			end
		end
	end

	local function neverTrades(name: string, arena)
		local trades = 0
		for _, hit in arena.log do
			for _, reply in arena.log do
				local isReply = hit.By < reply.By and hit.By == reply.Target and hit.Target == reply.By
				if isReply and hit.Outcome == "Hit" and reply.Outcome == "Hit" then
					local overlaps = hit.ContactAt >= reply.StartedAt and reply.ContactAt >= hit.StartedAt
					trades += if overlaps then 1 else 0
				end
			end
		end
		check(`{name}: no trades`, trades, 0)
	end

	for _, ping in PINGS do
		local name = `M1 string at {ping * 1000} ms`
		local arena, a, b = duel({ PingA = ping, PingB = 0.05 })
		a.Combatant:Attack(true)
		arena:Run(1.75)
		a.Combatant:Attack(false)
		arena:Run(1)
		check(`{name}: nothing refused`, refusals(a), "")
		check(`{name}: four swings`, #a.Swings, 4)
		check(`{name}: hits`, outcomes(arena, a.Id), "Hit Hit Hit Hit")
		check(`{name}: damage`, 1000 - b.Health, 10)
		local gaps, beats = {}, {}
		for index = 1, 3 do
			gaps[index] = string.format("%.2f", a.Swings[index + 1].StartedAt - a.Swings[index].StartedAt)
			beats[index] = string.format("%.2f", KIT.Attack[index].Opens.Attack)
		end
		check(`{name}: keeps the rhythm`, table.concat(gaps, " "), table.concat(beats, " "))
		agree(name, arena, { a, b })
	end

	for _, ping in PINGS do
		for _, victimPing in PINGS do
			local name = `escape at {ping * 1000}/{victimPing * 1000} ms`
			local arena, a, b = duel({ PingA = ping, PingB = victimPing, Jitter = 0.02, Seed = 7 })
			local firstHitAt, escapes = nil, 0
			b.Combatant.Struck:Connect(function(_, message)
				if message.Outcome == "Hit" then
					firstHitAt = firstHitAt or arena.time
				end
			end)
			b.Think = function(player, now)
				if firstHitAt and not player.Combatant.Fighter.Status:Has("Ragdolled") and now < firstHitAt + 1.5 then
					if player.Combatant:Dash("Left") then
						escapes += 1
					end
				end
			end
			a.Combatant:Attack(true)
			arena:Run(1.75)
			a.Combatant:Attack(false)
			arena:Run(0.25)
			check(`{name}: the string is a true combo`, escapes, 0)
		end
	end

	for _, ping in PINGS do
		local name = `spike at {ping * 1000} ms`
		local arena, a, b = duel({ PingA = ping, PingB = 0.05 })
		arena:Spike(a, 0.4, 0.2)
		a.Combatant:Attack(true)
		arena:Run(1.75)
		a.Combatant:Attack(false)
		arena:Run(1)
		check(`{name}: nothing refused`, refusals(a), "")
		check(`{name}: hits`, outcomes(arena, a.Id), "Hit Hit Hit Hit")
		agree(name, arena, { a, b })
	end

	do
		local arena, a, b = duel({ PingA = 0.15, PingB = 0.05 })
		arena:Spike(a, 0.3, 0.6)
		a.Combatant:Attack(true)
		arena:Run(1.75)
		a.Combatant:Attack(false)
		arena:Run(1)
		check("long spike: no swing refused", refusals(a), "")
		check("long spike: old hits are too late", string.find(outcomes(arena, a.Id), "TooLate") ~= nil, true)
		agree("long spike", arena, { a, b })
	end

	local results = { A = 0, B = 0 }
	for seed = 1, 60 do
		local random = Random.new(seed)
		local pingA = random:NextNumber(0, 0.25)
		local pingB = random:NextNumber(0, 0.25)
		local arena, a, b = duel({ PingA = pingA, PingB = pingB, Jitter = 0.03, Seed = seed })
		local lead = random:NextNumber(-0.2, 0.2)
		local name = `clash {seed}`
		local first, second = a, b
		if lead < 0 then
			first, second = b, a
		end
		local seenA, seenB = watchHits(a), watchHits(b)
		first.Combatant:Attack(true)
		first.Combatant:Attack(false)
		arena:Run(math.abs(lead))
		second.Combatant:Attack(true)
		second.Combatant:Attack(false)
		arena:Run(1.2)
		local hits = count(arena.log, function(entry)
			return entry.Outcome == "Hit"
		end)
		check(`{name}: exactly one hit`, hits, 1)
		if math.abs(lead) > 0.02 then
			check(`{name}: the earlier swing wins`, outcomes(arena, first.Id), "Hit")
		end
		check(`{name}: nobody sees a hit that did not count`, seenA.Fake + seenB.Fake, 0)
		check(`{name}: the winner sees it at once`, seenA.Shown + seenB.Shown, 1)
		results[if first == a then "A" else "B"] += 1
		agree(name, arena, { a, b })
	end

	for _, ping in PINGS do
		local name = `faster character at {ping * 1000} ms`
		local arena, a, b = duel({ PingA = ping, PingB = 0.1, KitA = "Plain" })
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		b.Combatant:Attack(true)
		b.Combatant:Attack(false)
		arena:Run(1.2)
		check(`{name}: the faster M1 lands`, outcomes(arena, a.Id), "Hit")
		check(`{name}: and takes nothing back`, a.Health, 1000)
		agree(name, arena, { a, b })
	end

	for _, ping in PINGS do
		local function trade(name: string, setUp, run)
			local arena, a, b = duel({ PingA = ping, PingB = ping })
			setUp(a, b, arena)
			arena:Run(0.6)
			local seen = watchHits(a)
			run(a, b, arena)
			a.Combatant:Attack(false)
			b.Combatant:Attack(false)
			arena:Run(1)
			name = `{name} at {ping * 1000} ms`
			check(`{name}: shown at once`, seen.Held, 0)
			check(`{name}: nothing taken back`, seen.Fake, 0)
			agree(name, arena, { a, b })
			return seen, name
		end

		local seen, name = trade("punishing a miss", function(_, b)
			b.Position = Vector3.new(0, 3, -12)
		end, function(a, b, arena)
			b.Combatant:Attack(true)
			b.Combatant:Attack(false)
			arena:Run(0.15)
			a.Velocity = AHEAD * 40
			a.Combatant:Attack(true)
			a.Combatant:Attack(false)
			arena:Run(0.2)
			a.Velocity = Vector3.zero
			arena:Run(0.4)
		end)
		check(`{name}: it lands`, seen.Shown, 1)

		seen, name = trade("string after winning a trade", function() end, function(a, b, arena)
			a.Combatant:Attack(true)
			arena:Run(0.1)
			b.Combatant:Attack(true)
			arena:Run(1.65)
		end)
		check(`{name}: all four land`, seen.Shown, 4)

		seen, name = trade("hitting a back turned to you", function(_, b)
			b.Look = AHEAD
		end, function(a, b, arena)
			b.Combatant:Attack(true)
			b.Combatant:Attack(false)
			arena:Run(0.1)
			a.Combatant:Attack(true)
			a.Combatant:Attack(false)
			arena:Run(0.6)
		end)
		check(`{name}: it lands`, seen.Shown, 1)
	end

	do
		local arena, a, b = duel({ PingA = 0.15, PingB = 0.15 })
		local seen = watchHits(a)
		a.Combatant:Receive("Swing", { By = b.Id, Move = FIRST.Index, At = arena.time - 0.1 })
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		arena:Run(1)
		check("a held hit that counts: held", seen.Held, 1)
		check("a held hit that counts: shown when the server agrees", seen.HeldHits, 1)
		check("a held hit that counts: damage", 1000 - b.Health, FIRST.Hits[1].Damage)
	end

	for _, ping in PINGS do
		local name = `hit by a third player at {ping * 1000} ms`
		local arena, a, b = duel({ PingA = ping, PingB = ping })
		local c = arena:Join({ Ping = ping, Position = Vector3.new(5, 3, 0), Look = -Vector3.xAxis })
		b.Look = AHEAD
		arena:Run(1)
		local seen = watchHits(a)
		c.Combatant:Attack(true)
		c.Combatant:Attack(false)
		arena:Run(0.1)
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		arena:Run(1)
		check(`{name}: the third player lands`, outcomes(arena, c.Id), "Hit")
		check(`{name}: nothing fake is shown`, seen.Fake, 0)
		check(`{name}: no hit back`, b.Health, 1000)
	end

	for _, pings in { { 0.05, 0.05 }, { 0.05, 0.2 }, { 0.2, 0.05 }, { 0.25, 0.25 } } do
		local name = `block at {pings[1] * 1000}/{pings[2] * 1000} ms`
		local arena, a, b = duel({ PingA = pings[1], PingB = pings[2] })
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		arena:Run(0.2)
		b.Combatant:Block(true)
		arena:Run(0.8)
		check(`{name}: raised in time`, outcomes(arena, a.Id), "Blocked")
		check(`{name}: no damage`, b.Health, 1000)
		b.Combatant:Block(false)
		agree(name, arena, { a, b })

		local late, c, d = duel({ PingA = pings[1], PingB = pings[2] })
		c.Combatant:Attack(true)
		c.Combatant:Attack(false)
		late:Run(CONTACT + 0.07)
		d.Combatant:Block(true)
		late:Run(0.8)
		check(`{name}: raised too late`, outcomes(late, c.Id), "Hit")
		d.Combatant:Block(false)
		agree(name .. " late", late, { c, d })
	end

	do
		local arena, a, b = duel({ PingA = 0.1, PingB = 0.1 })
		b.Look = AHEAD
		b.Combatant:Block(true)
		arena:Run(0.5)
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		arena:Run(0.8)
		check("block from behind: it hits", outcomes(arena, a.Id), "Hit")
		b.Combatant:Block(false)
	end

	for _, ping in PINGS do
		local name = `blocked string at {ping * 1000} ms`
		local arena, a, b = duel({ PingA = ping, PingB = 0.1 })
		b.Combatant:Block(true)
		arena:Run(0.6)
		a.Combatant:Attack(true)
		arena:Run(2.2)
		a.Combatant:Attack(false)
		check(`{name}: nothing refused`, refusals(a), "")
		check(`{name}: nothing got through`, b.Health, 1000)
		b.Combatant:Block(false)
		agree(name, arena, { a, b })
	end

	for _, ping in PINGS do
		local name = `downslam on a block at {ping * 1000} ms`
		local arena, a, b = duel({ PingA = ping, PingB = 0.1 })
		local ground = a.Position
		a.Think = function(player)
			local swings = #player.Swings
			player.Position = ground + Vector3.yAxis * (if swings >= 3 then 5 else 0)
			if swings >= 4 then
				player.Combatant:Attack(false)
			end
		end
		b.Combatant:Block(true)
		arena:Run(0.6)
		a.Combatant:Attack(true)
		arena:Run(3)
		check(`{name}: nothing refused`, refusals(a), "")
		check(`{name}: only the downslam lands`, outcomes(arena, a.Id), "Blocked Blocked Blocked Hit")
		check(`{name}: it does damage`, b.Health < 1000, true)
		b.Combatant:Block(false)
		agree(name, arena, { a, b })
	end

	for _, ping in PINGS do
		local name = `movestack at {ping * 1000} ms`
		local arena, a, b = duel({ PingA = ping, PingB = 0.05 })
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		arena:Run(0.1)
		check(`{name}: dash during the swing`, a.Combatant:Dash("Left") ~= nil, true)
		arena:Run(0.8)
		check(`{name}: nothing refused`, refusals(a), "")
		check(`{name}: the hit still lands`, outcomes(arena, a.Id), "Hit")
		check(`{name}: dash is on cooldown`, (a.Combatant:Dash("Right")), nil)
		agree(name, arena, { a, b })
	end

	for _, ping in PINGS do
		local name = `front dash at {ping * 1000} ms`
		local arena, a, b = duel({ PingA = ping, PingB = 0.05 })
		b.Position = Vector3.new(0, 3, -45)
		arena:Run(1)
		a.Velocity = AHEAD * 92
		check(`{name}: starts`, a.Combatant:Dash("Forward") ~= nil, true)
		a.Combatant.Attacker.Contact:Connect(function()
			a.Velocity = Vector3.zero
		end)
		arena:Run(1)
		check(`{name}: nothing refused`, refusals(a), "")
		check(`{name}: strikes`, outcomes(arena, a.Id), "Hit")
		check(`{name}: from far away it only flinches`, arena.log[1] and arena.log[1].IsClose, false)
		agree(name, arena, { a, b })
	end

	for _, ping in PINGS do
		local name = `close front dash at {ping * 1000} ms`
		local arena, a, b = duel({ PingA = ping, PingB = 0.05 })
		b.Position = Vector3.new(0, 3, -14)
		arena:Run(1)
		a.Combatant:Dash("Forward")
		a.Velocity = AHEAD * 28
		arena:Run(1)
		a.Velocity = Vector3.zero
		check(`{name}: tumbles`, arena.log[1] and arena.log[1].IsClose, true)
		check(`{name}: long stun`, #b.Inbox > 0 and b.Real.Status:LastEnd("Stunned") - arena.log[1].SettledAt > 1.4, true)
	end

	do
		local arena, a, b = duel({ PingA = 0.1, PingB = 0.05 })
		local c = arena:Join({ Ping = 0.05, Position = Vector3.new(0, 3, -40), Look = -AHEAD })
		b.Position = Vector3.new(0, 3, -32)
		b.Real.Status:Add("Ragdolled", 5)
		arena:Run(1)
		a.Velocity = AHEAD * 80
		a.Combatant:Dash("Forward")
		arena:Run(1)
		local standing = count(arena.log, function(entry)
			return entry.Target == c.Id and entry.Outcome == "Hit"
		end)
		check("front dash over a body: hits the one standing", standing, 1)
		check("front dash over a body: leaves the body alone", b.Health, 1000)
	end

	do
		local arena, a, b = duel({ PingA = 0.1, PingB = 0.05 })
		b.Health = 3
		a.Combatant:Attack(true)
		arena:Run(1.8)
		a.Combatant:Attack(false)
		arena:Run(0.5)
		local struck = count(b.Inbox, function(item)
			return item.Kind == "Struck"
		end)
		check("killing blow: the victim still feels it", struck, 2)
		check("killing blow: nothing lands after it", outcomes(arena, a.Id), "Hit Hit Gone Gone")
	end

	do
		local arena, a, b = duel({ PingA = 0.15, PingB = 0.05 })
		a.Combatant:Dash("Forward")
		arena:Run(0.15)
		check("feint: cancels", a.Combatant:Feint(), true)
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		arena:Run(1)
		check("feint: M1 comes out at once", refusals(a), "")
		check("feint: only the M1 hits", #arena.log == 1 and arena.log[1].Move, "Basic1")
		agree("feint", arena, { a, b })
	end

	for _, ping in PINGS do
		local name = `evasive at {ping * 1000} ms`
		local arena, a, b = duel({ PingA = 0.05, PingB = ping })
		a.Combatant:Attack(true)
		arena:Run(1.75)
		a.Combatant:Attack(false)
		arena:Run(0.5)
		check(`{name}: ragdolled`, b.Combatant.Fighter.Status:Has("Ragdolled"), true)
		local dash = b.Combatant:Dash("Left")
		check(`{name}: evades`, dash and dash.Action, "Evasive")
		arena:Run(0.4)
		check(`{name}: nothing refused`, refusals(b), "")
		check(`{name}: up on both sides`, b.Real.Status:Has("Ragdolled") or b.Combatant.Fighter.Status:Has("Ragdolled"), false)
		check(`{name}: immune`, b.Real.Status:Has("Immune"), true)
		agree(name, arena, { a, b })
	end

	do
		local arena, a, b = duel({ PingA = 0.05, PingB = 0.2 })
		b.Real.Status:Add("EvasiveCooldown", 30)
		a.Combatant:Attack(true)
		arena:Run(1.75)
		a.Combatant:Attack(false)
		arena:Run(0.4)
		check("fake evasive: starts on their screen", b.Combatant:Dash("Left") ~= nil, true)
		arena:Run(0.4)
		check("fake evasive: refused", refusals(b), "EvasiveCooldown")
		check("fake evasive: back in the ragdoll", b.Combatant.Fighter.Status:Has("Ragdolled"), true)
		check("fake evasive: the dash is undone", b.Combatant.Fighter.Status:Has("SideDashCooldown"), false)
	end

	do
		local arena, a, b = duel({ PingA = 0.1, PingB = 0.05 })
		b.Position = Vector3.new(0, 3, -40)
		arena:Run(0.5)
		a.Combatant:Attack(true)
		arena:Run(4)
		a.Combatant:Attack(false)
		check("whiffing: nothing refused", refusals(a), "")
		local slowest = 0
		for index = 2, #a.Swings do
			slowest = math.max(slowest, a.Swings[index].StartedAt - a.Swings[index - 1].StartedAt)
		end
		local cost = LAST.Hits[1].At + LAST.Endlag.Whiff
		check("whiffing: hit 4 costs its endlag", slowest >= cost - 0.01 and slowest <= cost + 0.05, true)
		agree("whiffing", arena, { a, b })
	end

	local burst = {
		Name = "Burst",
		Kit = "Test",
		Length = 0.8,
		Cooldown = 5,
		Opens = { Attack = 0.7, Skill = 0.7, Block = 0.7, Jump = 0.7 },
		Endlag = { Whiff = 0.4 },
		Hits = {
			{
				At = 0.2,
				Box = { Size = Vector3.new(8, 6, 10), Offset = Vector3.new(0, 0, -5) },
				Damage = 3,
				Stun = 0.5,
				Push = { Forward = 0, Time = 0.1, Force = 1000 },
				Shake = { Strength = 0.3, Time = 0.2 },
			},
			{
				At = 0.4,
				Box = { Size = Vector3.new(8, 6, 10), Offset = Vector3.new(0, 0, -5) },
				Damage = 5,
				Ragdoll = 2,
				Push = { Forward = 60, Up = 25, Time = 0.15, Force = 100000 },
				Shake = { Strength = 0.8, Time = 0.2 },
			},
		},
	}
	Schema.check(burst)
	table.insert(Moves.ByIndex, burst)
	burst.Index = #Moves.ByIndex
	local skilled = table.clone(KIT)
	skilled.Skills = { burst }

	for _, ping in PINGS do
		local name = `skill at {ping * 1000} ms`
		local arena = FakeArena.new({ Seed = 3, Jitter = 0.02 })
		local a = arena:Join({ Ping = ping, Position = Vector3.new(0, 3, 0), Look = AHEAD, CustomKit = skilled })
		local b = arena:Join({ Ping = 0.05, Position = Vector3.new(0, 3, -5), Look = -AHEAD })
		arena:Run(1)
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		arena:Run(FIRST.Opens.Skill - 0.2)
		a.Combatant:Skill(1)
		arena:Run(1.7)
		check(`{name}: waits for the M1, then comes out`, #a.Swings, 2)
		check(`{name}: starts on the beat`, math.abs(a.Swings[2].StartedAt - a.Swings[1].StartedAt - FIRST.Opens.Skill) < 0.02, true)
		check(`{name}: every hit lands`, outcomes(arena, a.Id), "Hit Hit Hit")
		check(`{name}: damage`, 1000 - b.Health, 10)
		a.Combatant:Skill(1)
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		check(`{name}: on cooldown, so the M1 comes out`, a.Swings[3] and a.Swings[3].Move.Name, "Basic1")
		check(`{name}: nothing refused`, refusals(a), "")
		agree(name, arena, { a, b })
	end

	do
		local arena, a, b = duel({ PingA = 0.1, PingB = 0.05 })
		a.Combatant:Skill(1)
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		check("empty skill key: does not hold up the M1", #a.Swings, 1)
		arena:Run(1)
		check("empty skill key: the M1 lands", outcomes(arena, a.Id), "Hit")
	end

	local juggle = table.clone(burst)
	juggle.Name = "Juggle"
	juggle.Index = nil
	juggle.Cooldown = nil
	juggle.Length = 0.4
	juggle.Opens = { Attack = 0.35, Skill = 0.35, Block = 0.35, Jump = 0.35 }
	juggle.Endlag = {}
	local lift = table.clone(burst.Hits[2])
	lift.At = 0.2
	lift.HitsRagdolled = true
	juggle.Hits = { lift }
	Schema.check(juggle)
	table.insert(Moves.ByIndex, juggle)
	juggle.Index = #Moves.ByIndex
	local juggler = table.clone(KIT)
	juggler.Skills = { juggle }

	local function flying(ping: number, victimPing: number)
		local arena = FakeArena.new({ Seed = 5, Jitter = 0.01 })
		local a = arena:Join({ Ping = ping, Position = Vector3.new(0, 3, 0), Look = AHEAD, CustomKit = juggler })
		local b = arena:Join({ Ping = victimPing, Position = Vector3.new(0, 3, -5), Look = -AHEAD })
		arena:Run(1)
		a.Combatant:Skill(1)
		arena:Run(0.2)
		local launchedAt = arena.time
		b.Combatant.Struck:Connect(function()
			b.Velocity = AHEAD * 40
		end)
		a.Think = function(_, now)
			a.Shown = { [b.Id] = Vector3.new(0, 3, -5) + AHEAD * 40 * (now - launchedAt) }
			a.Position = a.Shown[b.Id] - AHEAD * 5
		end
		return arena, a, b
	end

	for _, ping in PINGS do
		for _, victimPing in { 0, 0.05, 0.15 } do
			local name = `air hit at {ping * 1000}/{victimPing * 1000} ms`
			local arena, a, b = flying(ping, victimPing)
			arena:Run(0.2)
			a.Combatant:Skill(1)
			arena:Run(0.6)
			check(`{name}: lands on the body they see`, outcomes(arena, a.Id), "Hit Hit")
			check(`{name}: nothing refused`, refusals(a), "")
			b.Velocity = Vector3.zero
			agree(name, arena, { a, b })
		end
	end

	do
		local arena, a, b = flying(0.1, 0.1)
		arena:Run(0.25)
		check("air evade: starts", b.Combatant:Dash("Left") ~= nil, true)
		a.Combatant:Skill(1)
		arena:Run(0.6)
		local landed = count(arena.log, function(entry)
			return entry.Outcome == "Hit"
		end)
		check("air evade: beats the late hit", landed, 1)
		check("air evade: is not refused", refusals(b), "")
	end

	do
		local arena, a, b = flying(0.05, 0.05)
		a.Think = function()
			a.Shown = { [b.Id] = b.Position + AHEAD * 25 }
			a.Position = a.Shown[b.Id] - AHEAD * 5
		end
		arena:Run(0.2)
		a.Combatant:Skill(1)
		arena:Run(0.6)
		check("cheat, air hit far from the body", outcomes(arena, a.Id), "Hit OutOfPlace")
	end

	do
		local arena, a, b = duel({ PingA = 0.05, PingB = 0.05 })
		a.Real.Kit, a.Combatant.Fighter.Kit = juggler, juggler
		local downAt, upAt = nil, nil
		for _ = 1, 480 do
			a.Combatant:Skill(1)
			arena:Step()
			local isDown = b.Real.Status:Has("Ragdolled")
			downAt = downAt or (isDown and arena.time)
			upAt = upAt or (downAt and not isDown and arena.time)
		end
		check("juggle: cannot last forever", upAt ~= nil and upAt - downAt <= 4.1, true)
		check("juggle: lasts longer than one hit", upAt ~= nil and upAt - downAt > 2.5, true)
	end

	local function cheat(name: string, attempt, expected: string)
		local arena, a, b = duel({ PingA = 0.05, PingB = 0.05 })
		attempt(arena, a, b)
		arena:Run(0.6)
		check(`cheat, {name}`, refusals(a) .. outcomes(arena, a.Id), expected)
		return arena, a, b
	end

	cheat("two swings at once", function(arena, a)
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		a.Combatant.Fighter.Swing = nil
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
	end, "Attacking")
	cheat("straight to hit 4", function(arena, a)
		a.Combatant.Fighter.LastAttack = { Step = 3, StartedAt = arena.time }
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
	end, "WrongStep")
	cheat("long arms", function(arena, a, b)
		b.Position = Vector3.new(0, 3, -60)
		arena:Run(1)
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		local swing = a.Swings[1]
		arena:Run(CONTACT + 0.01)
		arena.referee:Claim(a.Real, {
			Id = swing.Id,
			Hit = 1,
			At = arena.time,
			Position = a.Position,
			Look = AHEAD,
			Targets = { { Id = b.Id, Position = Vector3.new(0, 3, -4), Guess = "Hit" } },
		})
	end, "OutOfPlace")
	cheat("a box from across the map", function(arena, a, b)
		b.Position = Vector3.new(0, 3, -60)
		arena:Run(1)
		a.Combatant:Attack(true)
		a.Combatant:Attack(false)
		local swing = a.Swings[1]
		arena:Run(CONTACT + 0.01)
		arena.referee:Claim(a.Real, {
			Id = swing.Id,
			Hit = 1,
			At = arena.time,
			Position = Vector3.new(0, 3, -56),
			Look = AHEAD,
			Targets = { { Id = b.Id, Position = b.Position, Guess = "Hit" } },
		})
	end, "OutOfPlace")
	cheat("broken numbers", function(arena, a, b)
		arena.referee:Act(a.Real, { Id = 1, Action = "Attack", Move = 1, At = 0 / 0 })
		arena.referee:Act(a.Real, { Id = 0 / 0, Action = "Attack", Move = 1, At = arena.time })
		arena.referee:Act(a.Real, { Id = 2, Action = "Attack", At = arena.time })
		arena.referee:Claim(a.Real, { Id = 9, Hit = 1, At = arena.time, Targets = {} })
		arena.referee:Cancel(a.Real, {})
	end, "WrongStep")

	for seed = 1, 25 do
		local random = Random.new(seed * 31)
		local arena = FakeArena.new({ Seed = seed, Jitter = 0.03 })
		local players = {}
		for index = 1, 4 do
			local angle = index * math.pi / 2
			local position = Vector3.new(math.cos(angle) * 2.5, 3, math.sin(angle) * 2.5)
			players[index] = arena:Join({
				Ping = random:NextNumber(0, 0.25),
				Position = position,
				Look = AHEAD,
				Kit = if index % 2 == 0 then "Plain" else "Ulquiorra",
			})
			players[index].Look = (Vector3.new(0, 3, 0) - position).Unit
			players[index].Think = function(player)
				local roll = random:NextNumber()
				local fighter = player.Combatant
				if roll < 0.04 then
					fighter:Attack(true)
				elseif roll < 0.06 then
					fighter:Attack(false)
				elseif roll < 0.07 then
					fighter:Block(true)
				elseif roll < 0.09 then
					fighter:Block(false)
				elseif roll < 0.1 then
					fighter:Dash(({ "Left", "Right", "Back", "Forward" })[random:NextInteger(1, 4)])
				end
			end
		end
		arena:Run(20)
		for _, player in players do
			player.Think = nil
			player.Combatant:Attack(false)
			player.Combatant:Block(false)
		end
		local name = `brawl {seed}`
		neverTrades(name, arena)
		for _, player in players do
			local bad = 0
			local list = {}
			for _, item in player.Inbox do
				if item.Kind == "Refused" and item.Message.Reason ~= "Stunned" and item.Message.Reason ~= "Ragdolled" then
					bad += 1
					table.insert(list, item.Message.Reason)
				end
			end
			check(`{name}: player {player.Id} only refused for being hit {table.concat(list, ",")}`, bad, 0)
		end
		agree(name, arena, players)
	end

	return passed, failures
end
