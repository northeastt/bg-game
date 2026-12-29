local Players = game:GetService("Players")

local Bridge = require(script.View.Bridge)
local GameCamera = require(script.View.GameCamera)
local Input = require(script.Input)
local Onlooker = require(script.View.Onlooker)
local Preload = require(script.Preload)
local Session = require(script.Session)

local PART_TIMEOUT = 10

local player = Players.LocalPlayer
local input = Input.new(player)
local session = nil

local function endSession()
	if session then
		session:Destroy()
		session = nil
	end
end

local function waitUntilReady(model: Model): Humanoid?
	local humanoid = model:WaitForChild("Humanoid", PART_TIMEOUT)
	local animator = humanoid and humanoid:WaitForChild("Animator", PART_TIMEOUT)
	if not animator or not model:WaitForChild("Torso", PART_TIMEOUT) then
		return nil
	end
	model:WaitForChild("HumanoidRootPart")
	while player.Character == model and not model:GetAttribute("FighterId") do
		model:GetAttributeChangedSignal("FighterId"):Wait()
	end
	local isAlive = player.Character == model and (humanoid :: Humanoid).Health > 0
	return if isAlive then humanoid :: Humanoid else nil
end

local function startSession(model: Model)
	endSession()
	local humanoid = waitUntilReady(model)
	if not humanoid then
		return
	end
	local current = Session.new(model, input)
	session = current
	humanoid.Died:Once(function()
		if session == current then
			endSession()
		end
	end)
end

task.spawn(Preload.run)
task.spawn(GameCamera.start, player)
Onlooker.start(player)
Bridge.start()
player.CharacterAdded:Connect(startSession)
player.CharacterRemoving:Connect(endSession)
if player.Character then
	startSession(player.Character)
end
