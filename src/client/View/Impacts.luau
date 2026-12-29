local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local HitBox = require(Framework.Rules.HitBox)

local DamageNumbers = require(script.Parent.DamageNumbers)
local Effects = require(script.Parent.Effects)
local Rivals = require(script.Parent.Parent.Combat.Rivals)
local Sounds = require(script.Parent.Sounds)

local Impacts = {}

local BLOCK_SOUNDS = 4
local BLADE = CFrame.new(0.234, 0.452, -1.387)

local function rootOf(model: Model?): BasePart?
	return model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Impacts.show(attacker: Model?, target: Model, hit, outcome: string)
	local root = rootOf(target)
	if not root then
		return
	end
	local position = Rivals.positionOf(target) :: Vector3
	local from = rootOf(attacker)
	local toAttacker = if from then HitBox.flat(from.Position - position) else root.CFrame.LookVector

	if outcome == "Blocked" then
		Effects.play("Block", CFrame.lookAlong(position, HitBox.flat(root.CFrame.LookVector)) * BLADE)
		Sounds.play("BlockHit" .. math.random(BLOCK_SOUNDS), target:GetAttribute("Kit"), root)
	elseif outcome == "Hit" then
		DamageNumbers.show(position, hit.Damage)
		if hit.Effect then
			Effects.play(hit.Effect, CFrame.lookAlong(position, -toAttacker))
		end
		if hit.Sound then
			Sounds.play(hit.Sound, attacker and attacker:GetAttribute("Kit"), root)
		end
	end
end

return Impacts
