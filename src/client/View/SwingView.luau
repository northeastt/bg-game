local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local View = require(Framework.Config.View)

local Effects = require(script.Parent.Effects)
local Sounds = require(script.Parent.Sounds)

local SwingView = {}

function SwingView.attach(character, combatant, shake)
	local style = combatant.Fighter.Kit.Name
	local cleanup = character.Cleanup
	local root = character.Root

	cleanup:Add(combatant.Attacker.Started:Connect(function(swing)
		local elapsed = workspace:GetServerTimeNow() - swing.StartedAt
		Sounds.whoosh(swing.Move, root, elapsed, function()
			return not swing.IsOver
		end)
	end))
	cleanup:Add(combatant.Guard.Raised:Connect(function()
		Sounds.play("BlockStart", style, root)
	end))
	cleanup:Add(combatant.Dasher.Started:Connect(function(dash)
		Sounds.play(dash.Action, style, root)
		if dash.Action == "Evasive" then
			Effects.play("Evasive", root.CFrame)
			shake:Play(View.EvasiveShake.Strength, View.EvasiveShake.Time)
		end
	end))
end

return SwingView
