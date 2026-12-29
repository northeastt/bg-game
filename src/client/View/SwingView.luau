local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local View = require(Framework.Config.View)

local Effects = require(script.Parent.Effects)
local Slams = require(script.Parent.Slams)
local Sounds = require(script.Parent.Sounds)

local SwingView = {}

function SwingView.attach(character, combatant, shake)
	local style = combatant.Fighter.Kit.Name
	local cleanup = character.Cleanup
	local root = character.Root
	local slam = nil

	cleanup:Add(combatant.Attacker.Started:Connect(function(swing)
		local elapsed = workspace:GetServerTimeNow() - swing.StartedAt
		local function isGoing()
			return not swing.IsOver
		end
		Sounds.whoosh(swing.Move, root, elapsed, isGoing)
		slam = Slams.follow(swing.Move, character.Model, elapsed, isGoing)
	end))
	cleanup:Add(combatant.Attacker.Contact:Connect(function(_, strikes)
		if not slam or not strikes[1] then
			return
		elseif strikes[1].IsHeld then
			slam:Hold()
		else
			slam:Burst()
		end
	end))
	cleanup:Add(combatant.Attacker.Released:Connect(function(_, strike)
		if slam and strike.Outcome == "Hit" then
			slam:Burst()
		end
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
