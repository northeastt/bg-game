local Schema = {}

local OUTCOMES = { Whiff = "number?", Hit = "number?", Blocked = "number?" }

local PUSH = {
	Forward = "number",
	Up = "number?",
	Time = "number",
	Force = "number",
	Fades = "boolean?",
	TurnsToFace = "boolean?",
	Tip = "number?",
}

local AIR = { Lead = "number", Fall = "number" }
local GROUND = { Effect = "string", Ahead = "number" }

local HIT = {
	At = "number",
	Until = "number?",
	Box = { Size = "Vector3", Offset = "Vector3" },
	Damage = "number",
	Stun = "number?",
	Ragdoll = "number?",
	Push = PUSH,
	Follow = { Optional = PUSH },
	Shake = { Strength = "number", Time = "number" },
	Reaction = "string?",
	Effect = "string?",
	Sound = "string?",
	Unblockable = "boolean?",
	HitsRagdolled = "boolean?",
}

local CLOSE = table.clone(HIT)
CLOSE.Range = "number"
HIT.Close = { Optional = CLOSE }

local MOVE = {
	Name = "string",
	Kit = "string",
	Length = "number",
	Cooldown = "number?",
	Opens = {
		Attack = "number?",
		Skill = "number?",
		Block = "number?",
		SideDash = "number?",
		BackDash = "number?",
		FrontDash = "number?",
		Jump = "number?",
	},
	Endlag = OUTCOMES,
	Stumble = { Optional = OUTCOMES },
	EndsOnContact = "boolean?",
	CanFeint = "boolean?",
	Animation = "string?",
	Blend = "number?",
	Bridge = "number?",
	OneHanded = "boolean?",
	Settle = "number?",
	Air = { Optional = AIR },
	Ground = { Optional = GROUND },
	Whoosh = { Optional = { Sound = "string", Lead = "number" } },
	Hits = { List = HIT },
}

local function validate(value: any, rule: any, path: string)
	if type(rule) == "string" then
		local kind = string.gsub(rule, "%?$", "")
		local isOptional = kind ~= rule
		if not (isOptional and value == nil) and typeof(value) ~= kind then
			error(`{path} should be a {kind}, got {typeof(value)}`, 0)
		end
	elseif rule.Optional then
		if value ~= nil then
			validate(value, rule.Optional, path)
		end
	elseif type(value) ~= "table" then
		error(`{path} is missing`, 0)
	elseif rule.List then
		if #value == 0 then
			error(`{path} is empty`, 0)
		end
		for index, item in value do
			validate(item, rule.List, `{path}[{index}]`)
		end
	else
		for key in value do
			if rule[key] == nil then
				error(`{path}.{key} is not a known setting`, 0)
			end
		end
		for key, child in rule do
			validate(value[key], child, `{path}.{key}`)
		end
	end
end

function Schema.check(move)
	local path = `{move.Kit}.{move.Name}`
	validate(move, MOVE, path)

	local last = move.Hits[#move.Hits]
	local lastContact = last.Until or last.At
	for _, action in { "Attack", "Skill", "Block" } do
		if not move.Opens[action] then
			error(`{path}.Opens.{action} is missing`, 0)
		end
	end
	for action, opensAt in move.Opens do
		if action ~= "SideDash" and opensAt < lastContact then
			error(`{path}.Opens.{action} must come after the last hit at {lastContact}`, 0)
		elseif opensAt > move.Length then
			error(`{path}.Length must cover Opens.{action} at {opensAt}`, 0)
		end
	end
end

return Schema
