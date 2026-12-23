local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local Bindings = require(Framework.Config.Input)

local Input = {}
Input.__index = Input

local function addAction(context: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	return action
end

function Input.new(player: Player)
	local context = Instance.new("InputContext")
	context.Name = "Combat"

	local actions = {}
	for name, keys in Bindings do
		actions[name] = addAction(context, name, keys)
	end
	context.Parent = player
	return setmetatable({ context = context, actions = actions }, Input)
end

function Input:OnPressed(name: string, handler: () -> ()): RBXScriptConnection
	return self.actions[name].Pressed:Connect(function()
		if not UserInputService:GetFocusedTextBox() then
			handler()
		end
	end)
end

function Input:OnReleased(name: string, handler: () -> ()): RBXScriptConnection
	return self.actions[name].Released:Connect(handler)
end

function Input:IsHeld(name: string): boolean
	return self.actions[name]:GetState() == true
end

function Input:AddTouchButton(name: string, button: GuiButton)
	local binding = Instance.new("InputBinding")
	binding.Name = "Touch"
	binding.UIButton = button
	binding.Parent = self.actions[name]
end

function Input:SetEnabled(isEnabled: boolean)
	self.context.Enabled = isEnabled
end

return Input
