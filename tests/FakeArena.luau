return function(Framework)
	local Combatant = require(Framework.Combat.Combatant)
	local Fighter = require(Framework.Combat.Fighter)
	local History = require(Framework.Combat.History)
	local Moves = require(Framework.Moves)
	local Referee = require(Framework.Combat.Referee)

	local FakeArena = {}
	FakeArena.__index = FakeArena

	local TICK = 1 / 60
	local INTERPOLATION = 0.05
	local PUBLIC = { "Blocking", "Ragdolled", "Immune" }

	local Wire = {}
	Wire.__index = Wire

	function Wire.new(arena, delay: number)
		return setmetatable({ arena = arena, delay = delay, queue = {}, lastAt = -math.huge }, Wire)
	end

	function Wire:Send(handler, ...)
		local arena = self.arena
		local jitter = arena.random:NextNumber(0, arena.jitter)
		local arrivesAt = math.max(arena.time + self.delay + jitter + arena:SpikeLeft(self), self.lastAt)
		self.lastAt = arrivesAt
		table.insert(self.queue, { At = arrivesAt, Handler = handler, Values = table.pack(...) })
	end

	function Wire:Deliver()
		while self.queue[1] and self.queue[1].At <= self.arena.time do
			local item = table.remove(self.queue, 1)
			item.Handler(table.unpack(item.Values, 1, item.Values.n))
		end
	end

	function FakeArena.new(options)
		local self = setmetatable({
			time = 1000,
			random = Random.new(options.Seed or 1),
			jitter = options.Jitter or 0,
			spikes = {},
			players = {},
			history = History.new(),
			log = {},
		}, FakeArena)
		self.referee = Referee.new({
			Now = function()
				return self.time
			end,
			Send = function(fighter, kind, message)
				local player = self.players[fighter.Id]
				player.Down:Send(function()
					table.insert(player.Inbox, { Kind = kind, Message = message, At = self.time })
					player.Combatant:Receive(kind, message)
				end)
			end,
			History = self.history,
			World = {
				Latency = function(id)
					return self.players[id].Up.delay
				end,
				Damage = function(targetId, amount)
					local target = self.players[targetId]
					target.Health -= amount
					if target.Health <= 0 then
						self.referee:Remove(target.Real)
					end
				end,
			},
		})
		self.referee.Swung:Connect(function(fighter, swing)
			for _, player in self.players do
				if player.Id ~= fighter.Id then
					player.Down:Send(function()
						player.Combatant:Receive("Swing", {
							By = fighter.Id,
							Move = swing.Move.Index,
							At = swing.StartedAt,
						})
					end)
				end
			end
		end)
		self.referee.Settled:Connect(function(case)
			for _, player in self.players do
				if player.Id ~= case.By and player.Id ~= case.Target then
					player.Down:Send(function()
						player.Combatant:Receive("Show", {
							By = case.By,
							Target = case.Target,
							Move = case.Claim.Swing.Move.Index,
							Hit = case.Claim.Hit,
							Outcome = case.Outcome,
							IsClose = case.IsClose,
						})
					end)
				end
			end
			table.insert(self.log, {
				By = case.Attacker.Fighter.Id,
				Target = case.Target,
				Outcome = case.Outcome,
				ContactAt = case.ContactAt,
				StartedAt = case.StartedAt,
				SettledAt = self.time,
				Move = case.Claim.Swing.Move.Name,
				IsClose = case.IsClose,
			})
		end)
		return self
	end

	function FakeArena:SpikeLeft(wire): number
		for _, spike in self.spikes do
			if spike.Player.Up == wire or spike.Player.Down == wire then
				if self.time >= spike.From and self.time < spike.Until then
					return spike.Until - self.time
				end
			end
		end
		return 0
	end

	function FakeArena:Spike(player, after: number, length: number)
		table.insert(self.spikes, {
			Player = player,
			From = self.time + after,
			Until = self.time + after + length,
		})
	end

	function FakeArena:Join(options)
		local id = #self.players + 1
		local ping = options.Ping or 0
		local now = function()
			return self.time
		end
		local player = {
			Id = id,
			Position = options.Position,
			Look = options.Look,
			Velocity = Vector3.zero,
			IsJumpHeld = false,
			Health = 1000,
			Track = History.new(),
			Inbox = {},
			Swings = {},
			Dashes = {},
		}
		player.Up = Wire.new(self, ping / 2)
		player.Down = Wire.new(self, ping / 2)
		player.Real = Fighter.new(id, options.CustomKit or Moves.Kit(options.Kit or "Ulquiorra"), now)
		self.players[id] = player
		self.referee:Add(player.Real)

		player.Combatant = Combatant.new(Fighter.new(id, player.Real.Kit, now), {
			Now = now,
			Send = function(kind, message)
				player.Up:Send(function()
					self.referee[kind](self.referee, player.Real, message)
				end)
			end,
			World = {
				Body = function()
					return {
						Position = player.Position,
						Look = player.Look,
						Height = player.Position.Y,
						IsJumpHeld = player.IsJumpHeld,
					}
				end,
				Others = function()
					return self:Seen(player, ping / 2)
				end,
			},
		})
		player.Combatant.Attacker.Started:Connect(function(swing)
			table.insert(player.Swings, swing)
		end)
		player.Combatant.Dasher.Started:Connect(function(dash)
			table.insert(player.Dashes, dash)
		end)
		return player
	end

	function FakeArena:Seen(viewer, delay: number)
		local others = {}
		local seenAt = self.time - delay - INTERPOLATION
		for _, other in self.players do
			if other ~= viewer then
				local sample = self.history:Find(other.Id, seenAt)
				if sample then
					local seen = { Id = other.Id, Position = sample.Position, Look = sample.Look }
					local shown = viewer.Shown and viewer.Shown[other.Id]
					seen.Position = shown or seen.Position
					for _, name in PUBLIC do
						seen["Is" .. name] = other.Real.Status:HasAt(name, seenAt)
					end
					seen.IsRagdolled = seen.IsRagdolled or shown ~= nil
					table.insert(others, seen)
				end
			end
		end
		return others
	end

	function FakeArena:Step()
		self.time += TICK
		for _, player in self.players do
			player.Position += player.Velocity * TICK
			local delay = player.Up.delay
			player.Track:Record(player.Id, self.time, player.Position, player.Look)
			local arrived = player.Track:Find(player.Id, self.time - delay)
			self.history:Record(player.Id, self.time, arrived.Position, arrived.Look)
		end
		for _, player in self.players do
			player.Up:Deliver()
		end
		self.referee:Step()
		for _, player in self.players do
			player.Down:Deliver()
			player.Combatant:Step()
			if player.Think then
				player.Think(player, self.time)
			end
		end
	end

	function FakeArena:Run(seconds: number)
		local till = self.time + seconds
		while self.time < till do
			self:Step()
		end
	end

	return FakeArena
end
