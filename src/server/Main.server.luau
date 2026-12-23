local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage.Framework
local Ragdoll = require(Framework.Motion.Ragdoll)

local Arena = require(script.Parent.Arena)
local Dummies = require(script.Parent.Npc.Dummies)
local PlayerLink = require(script.Parent.PlayerLink)

Ragdoll.RegisterGroups()

local arena = Arena.new()
PlayerLink.start(arena)
local dummies = Dummies.new(arena)

RunService.Heartbeat:Connect(function()
	dummies:Step()
	arena:Step()
end)
