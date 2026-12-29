local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage.Framework
local Referee = require(Framework.Combat.Referee)
local Signal = require(Framework.Packages.Signal)

local Roster = require(script.Parent.Roster)

local Arena = {}
Arena.__index = Arena

local ENTRY_POINTS = { Act = true, Claim = true, Cancel = true }
local SHOWN = { Hit = true, Blocked = true }

local function serverTime(): number
	return workspace:GetServerTimeNow()
end

function Arena.new(now: (() -> number)?)
	local clock = now or serverTime
	local roster = Roster.new(clock)
	local self = setmetatable({
		Now = clock,
		Roster = roster,
		Shown = Signal.new(),
		Swung = Signal.new(),
	}, Arena)

	self.referee = Referee.new({
		Now = clock,
		History = roster.History,
		Send = function(fighter, kind, message)
			local entry = roster.Entries[fighter.Id]
			if entry then
				entry.Receive(kind, message)
			end
		end,
		World = {
			Latency = function(id)
				local entry = roster.Entries[id]
				return if entry and entry.Player then entry.Player:GetNetworkPing() / 2 else 0
			end,
			Damage = function(id, amount)
				local entry = roster.Entries[id]
				if entry then
					entry.Humanoid:TakeDamage(amount)
				end
			end,
		},
	})
	roster.Joined:Connect(function(entry)
		self.referee:Add(entry.Fighter)
	end)
	roster.Left:Connect(function(entry)
		self.referee:Remove(entry.Fighter)
	end)
	self.referee.Settled:Connect(function(case)
		self:Show(case)
	end)
	self.referee.Swung:Connect(function(fighter, swing)
		self.Swung:Fire({ By = fighter.Id, Move = swing.Move.Index, At = swing.StartedAt })
	end)
	return self
end

function Arena:Receive(entry, kind: string, message)
	if ENTRY_POINTS[kind] then
		self.referee[kind](self.referee, entry.Fighter, message)
	end
end

function Arena:Show(case)
	if not SHOWN[case.Outcome] then
		return
	end
	self.Shown:Fire({
		By = case.Attacker.Fighter.Id,
		Target = case.Target,
		Move = case.Claim.Swing.Move.Index,
		Hit = case.Claim.Hit,
		Outcome = case.Outcome,
		IsClose = case.IsClose,
	})
end

function Arena:Step()
	self.Roster:Step()
	self.referee:Step()
end

return Arena
