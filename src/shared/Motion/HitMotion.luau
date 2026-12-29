local RunService = game:GetService("RunService")

local Framework = script.Parent.Parent
local Curves = require(Framework.Rules.Curves)
local HitBox = require(Framework.Rules.HitBox)
local Mover = require(script.Parent.Mover)
local Ragdoll = require(script.Parent.Ragdoll)
local View = require(Framework.Config.View)

local HitMotion = {}

local BLOCK_REACTIONS = { "BlockReact1", "BlockReact2" }

local function turnTo(character, look: Vector3, alpha: number)
	local root = character.Root
	root.CFrame = root.CFrame:Lerp(CFrame.lookAlong(root.Position, look), alpha)
end

function HitMotion.push(character, push, direction: Vector3)
	local flat = HitBox.flat(direction)
	local velocity = flat * push.Forward + Vector3.yAxis * (push.Up or 0)
	local startedAt = os.clock()
	local step
	local mover = Mover.Start(character.Root, {
		Velocity = velocity,
		Force = Vector3.new(push.Force, if push.Up then push.Force else 0, push.Force),
		Duration = push.Time,
		OnStop = function(reason)
			if step then
				step:Disconnect()
			end
			if push.Tip and reason == "Finished" and character.Root.Parent then
				character.Root.AssemblyAngularVelocity += Vector3.yAxis:Cross(flat) * push.Tip
			end
		end,
	})
	if not push.Fades and not push.TurnsToFace then
		return
	end
	if push.TurnsToFace then
		character.Status:Add("NoTurn", push.Time)
	end
	step = RunService.PreSimulation:Connect(function(deltaTime)
		local elapsed = os.clock() - startedAt
		if push.Fades then
			mover:SetVelocity(velocity * math.clamp(1 - elapsed / push.Time, 0, 1))
		end
		if push.TurnsToFace and elapsed < View.FaceAttackerTime * 2 then
			turnTo(character, -flat, Curves.approach(3 / View.FaceAttackerTime, deltaTime))
		end
	end)
end

function HitMotion.settle(character)
	local model, status = character.Model, character.Status
	local isUp = character.Humanoid.Health > 0 and not status:Has("Ragdolled")
	if isUp and RunService:IsClient() and Ragdoll.IsLimp(model) then
		Ragdoll.SetJoints(model, false, true)
	end
	Ragdoll.UpdateSolid(model, status:Has("Dashing"))
end

local function followRagdoll(character)
	local function setLimp(isLimp: boolean)
		Ragdoll.SetJoints(character.Model, isLimp, true)
		Ragdoll.SetBody(character.Humanoid, isLimp)
	end
	character.Cleanup:Add(character.Status.Added:Connect(function(name)
		if name == "Ragdolled" then
			setLimp(true)
		end
	end))
	character.Cleanup:Add(character.Status.Removed:Connect(function(name)
		if name == "Ragdolled" then
			setLimp(false)
			if character.Status:Has("Dashing") then
				Ragdoll.Stand(character.Model)
			else
				character.Clips:Play("Getup", View.Getup)
			end
		end
	end))
	character.Cleanup:Add(RunService.PreSimulation:Connect(function()
		HitMotion.settle(character)
	end))
end

function HitMotion.attach(character, combatant)
	local flinch = nil
	followRagdoll(character)
	character.Cleanup:Add(character.Status.Removed:Connect(function(name)
		if name == "Ragdolled" and flinch then
			character.Clips:Stop(flinch, View.React.StopFade)
		end
	end))
	character.Cleanup:Add(combatant.Struck:Connect(function(hit, message)
		if message.Outcome == "Blocked" then
			character.Clips:Play(BLOCK_REACTIONS[math.random(#BLOCK_REACTIONS)], View.BlockReact)
			return
		end
		if hit.Reaction then
			flinch = hit.Reaction
			character.Clips:Play(hit.Reaction, View.React)
		end
		HitMotion.push(character, hit.Push, message.Direction)
	end))
end

return HitMotion
