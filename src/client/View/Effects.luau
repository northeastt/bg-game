local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local MaxDistance = require(Framework.Config.View).EffectDistance

local Effects = {}

local EMITTER = "Part_Icles"

local emitter = nil
local warned = {}

local function warnOnce(message: string)
	if RunService:IsStudio() and not warned[message] then
		warned[message] = true
		warn(message)
	end
end

local function findEmitter()
	if emitter then
		return emitter
	end
	local module = ReplicatedStorage:FindFirstChild(EMITTER)
	if not module then
		warnOnce(`Effects are off: there is no {EMITTER} emit module in ReplicatedStorage`)
		return nil
	end
	emitter = require(module) :: any
	emitter:Activate()
	return emitter
end

local function findFolder(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	return assets and assets:FindFirstChild("Effects")
end

function Effects.preload()
	local folder = findFolder()
	local module = folder and findEmitter()
	if module then
		module:Preload(folder, true)
	end
end

function Effects.play(name: string, frame: CFrame)
	if (workspace.CurrentCamera.CFrame.Position - frame.Position).Magnitude > MaxDistance then
		return
	end
	local module = findEmitter()
	if not module then
		return
	end
	local folder = findFolder()
	local template = folder and folder:FindFirstChild(name)
	if not template then
		warnOnce(`No effect named {name} in ReplicatedStorage.Assets.Effects`)
		return
	end
	module:AbsoluteEmitAt(template, frame)
end

return Effects
