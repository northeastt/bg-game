local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local BodyPad = require(Framework.Config.Combat).Reach.BodyPad
local HitBox = require(Framework.Rules.HitBox)

local HitboxView = {}

local SHOW_TIME = 0.5
local MISS = Color3.fromRGB(255, 220, 90)
local COLORS = { Hit = Color3.fromRGB(255, 70, 70), Blocked = Color3.fromRGB(90, 150, 255) }

local function draw(size: Vector3, frame: CFrame, color: Color3)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Transparency = 0.75
	part.Color = color
	part.Size = size
	part.CFrame = frame
	part.Parent = workspace
	Debris:AddItem(part, SHOW_TIME)
end

function HitboxView.attach(character, combatant, input)
	local isOn = false
	local cleanup = character.Cleanup
	local attacker = combatant.Attacker

	local function drawBox(position: Vector3, look: Vector3, box, color: Color3)
		draw(box.Size + BodyPad * 2, HitBox.frame(position, look, box), color)
	end

	cleanup:Add(input:OnPressed("Hitboxes", function()
		isOn = not isOn
		print(`Hit boxes {if isOn then "on" else "off"}`)
	end))
	cleanup:Add(attacker.Started:Connect(function(swing)
		for _, hit in if isOn then swing.Move.Hits else {} do
			task.delay(hit.At - (workspace:GetServerTimeNow() - swing.StartedAt), function()
				if not swing.IsOver and swing.Outcome == "Whiff" then
					local frame = character.Root.CFrame
					drawBox(frame.Position, frame.LookVector, hit.Box, MISS)
				end
			end)
		end
	end))
	cleanup:Add(attacker.Contact:Connect(function(claim, strikes)
		if not isOn then
			return
		end
		local box = claim.Swing.Move.Hits[claim.Hit].Box
		drawBox(claim.Position, claim.Look, box, COLORS[strikes[1].Guess] or MISS)
		for _, strike in strikes do
			draw(Vector3.one, CFrame.new(strike.Position), COLORS[strike.Guess] or MISS)
		end
	end))
end

return HitboxView
