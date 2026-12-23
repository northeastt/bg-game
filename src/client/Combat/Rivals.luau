local CollectionService = game:GetService("CollectionService")

local Rivals = {}

local TAG = "Fighter"

local function livingRoot(model: Model): BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Rivals.find(id: number): Model?
	for _, model in CollectionService:GetTagged(TAG) do
		if model:GetAttribute("FighterId") == id then
			return model
		end
	end
	return nil
end

function Rivals.others(myId: number)
	local others = {}
	for _, model in CollectionService:GetTagged(TAG) do
		local id = model:GetAttribute("FighterId")
		local root = id ~= myId and livingRoot(model)
		if id and root then
			table.insert(others, {
				Id = id,
				Model = model,
				Position = root.Position,
				Look = root.CFrame.LookVector,
				IsBlocking = model:GetAttribute("Blocking") == true,
				IsRagdolled = model:GetAttribute("Ragdolled") == true,
				IsImmune = model:GetAttribute("Immune") == true,
			})
		end
	end
	return others
end

function Rivals.each(callback: (model: Model) -> ()): RBXScriptConnection
	for _, model in CollectionService:GetTagged(TAG) do
		task.spawn(callback, model)
	end
	return CollectionService:GetInstanceAddedSignal(TAG):Connect(callback)
end

return Rivals
