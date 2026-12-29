local Framework = script.Parent.Parent
local Attacker = require(script.Parent.Attacker)
local Dasher = require(script.Parent.Dasher)
local Guard = require(script.Parent.Guard)
local Impact = require(Framework.Rules.Impact)
local Moves = require(Framework.Moves)
local Signal = require(Framework.Packages.Signal)
local Threats = require(script.Parent.Threats)

local Combatant = {}
Combatant.__index = Combatant

function Combatant.new(fighter, options)
	local threats = Threats.new(fighter, options)
	local self = setmetatable({
		Fighter = fighter,
		Threats = threats,
		Attacker = Attacker.new(fighter, options, threats),
		Guard = Guard.new(fighter, options),
		Dasher = Dasher.new(fighter, options),
		Struck = Signal.new(),
		Refused = Signal.new(),
		Landed = Signal.new(),
		now = options.Now,
	}, Combatant)

	self.Guard.Raised:Connect(function()
		self.Attacker:End("Guarded")
	end)
	return self
end

function Combatant:Attack(isHeld: boolean)
	self.Attacker:Step()
	if isHeld then
		self.Attacker:Press()
	else
		self.Attacker:Release()
	end
end

function Combatant:Skill(slot: number)
	self.Attacker:Step()
	self.Attacker:PressSkill(slot)
end

function Combatant:Block(isHeld: boolean)
	self.Attacker:Step()
	if isHeld then
		self.Guard:Hold()
	else
		self.Guard:Release()
	end
end

function Combatant:Feint(): boolean
	self.Attacker:Step()
	return self.Attacker:Cancel()
end

function Combatant:Dash(direction: string)
	self.Attacker:Step()
	local dash, reason = self.Dasher:Try(direction)
	if dash and dash.Action == "FrontDash" then
		self.Attacker:Begin(dash.Id, self.Fighter.Kit.DashStrike, dash.StartedAt)
	end
	return dash, reason
end

function Combatant:Step()
	self.Fighter.Status:Step()
	self.Threats:Step()
	self.Attacker:Step()
	self.Guard:Step()
	self.Attacker:TryStart()
end

function Combatant:Receive(kind: string, message)
	if kind == "Refused" then
		self:OnRefused(message)
	elseif kind == "Landed" then
		self.Attacker:Landed(message)
		self.Landed:Fire(message)
	elseif kind == "Struck" then
		self:OnStruck(message)
	elseif kind == "Swing" then
		self.Threats:Add(message)
	elseif kind == "Show" then
		self.Threats:Witness(message)
	elseif kind == "Status" then
		self:OnStatus(message)
	end
end

function Combatant:OnRefused(message)
	self.Attacker:Refused(message.Id)
	self.Guard:Refused(message.Id)
	self.Fighter.Status:Undo(message.Id)
	if message.Action == "Attack" then
		self.Attacker:ResetCombo(message.Id)
	end
	self.Refused:Fire(message)
end

function Combatant:OnStruck(message)
	local move = Moves.ByIndex[message.Move]
	local hit = Impact.variant(move.Hits[message.Hit], message.IsClose)
	if message.Outcome == "Hit" then
		local now = self.now()
		self.Attacker:End("Struck")
		Impact.apply(self.Fighter, hit, now, now)
		if hit.Stun or hit.Ragdoll then
			self.Fighter.LastAttack = nil
		end
	end
	self.Struck:Fire(hit, message)
end

function Combatant:OnStatus(message)
	if message.Duration > 0 then
		self.Fighter.Status:Add(message.Name, message.Duration)
	else
		self.Fighter.Status:Remove(message.Name)
	end
end

return Combatant
