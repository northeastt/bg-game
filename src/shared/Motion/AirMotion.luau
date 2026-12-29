local RunService = game:GetService("RunService")

local Framework = script.Parent.Parent
local AirRules = require(Framework.Rules.AirRules)
local Mover = require(script.Parent.Mover)

local AirMotion = {}

local FORCE = Vector3.new(0, 200000, 0)
local LONGEST_FALL = 0.4

function AirMotion.start(character, swing, now: () -> number)
	local move = swing.Move
	local root = character.Root
	if not move.Air or Mover.Get(root) then
		return nil
	end

	local hangsUntil = swing.StartedAt + AirRules.hangTime(move)
	local rising = root.AssemblyLinearVelocity.Y
	local step
	local mover = Mover.Start(root, {
		Velocity = Vector3.yAxis * AirRules.speedAt(move, rising, now() - swing.StartedAt),
		Force = FORCE,
		Duration = move.Hits[1].At + LONGEST_FALL,
		OnStop = function()
			if step then
				step:Disconnect()
			end
		end,
	})
	step = RunService.PreSimulation:Connect(function()
		if now() > hangsUntil and character.Humanoid.FloorMaterial ~= Enum.Material.Air then
			mover:Stop("Landed")
			return
		end
		mover:SetVelocity(Vector3.yAxis * AirRules.speedAt(move, rising, now() - swing.StartedAt))
	end)
	return mover
end

return AirMotion
