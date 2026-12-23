local Framework = script.Parent.Parent
local Cleanup = require(Framework.Util.Cleanup)
local Clips = require(script.Parent.Clips)
local HitBox = require(Framework.Rules.HitBox)

local Character = {}
Character.__index = Character

function Character.new(model: Model, fighter)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local animator = humanoid:FindFirstChildOfClass("Animator") :: Animator
	return setmetatable({
		Model = model,
		Humanoid = humanoid,
		Root = root,
		RootJoint = root:FindFirstChild("RootJoint"),
		Clips = Clips.new(animator, fighter.Kit.Name),
		Status = fighter.Status,
		Cleanup = Cleanup.new(),
	}, Character)
end

function Character:FlatLook(): Vector3
	return HitBox.flat(self.Root.CFrame.LookVector)
end

function Character:Destroy()
	self.Cleanup:Run()
end

return Character
