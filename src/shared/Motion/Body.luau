local Character = require(script.Parent.Character)
local DashMotion = require(script.Parent.DashMotion)
local GuardMotion = require(script.Parent.GuardMotion)
local HitMotion = require(script.Parent.HitMotion)
local SwingMotion = require(script.Parent.SwingMotion)

local Body = {}

function Body.new(model: Model, combatant, options)
	local character = Character.new(model, combatant.Fighter)
	SwingMotion.attach(character, combatant, options.Now)
	GuardMotion.attach(character, combatant)
	HitMotion.attach(character, combatant)
	DashMotion.attach(character, combatant, options.HeadingFor or function(direction)
		return Body.headingFrom(character:FlatLook(), direction)
	end)
	return character
end

function Body.headingFrom(look: Vector3, direction: string): Vector3
	local right = look:Cross(Vector3.yAxis)
	if direction == "Left" then
		return -right
	elseif direction == "Right" then
		return right
	end
	return if direction == "Back" then -look else look
end

return Body
