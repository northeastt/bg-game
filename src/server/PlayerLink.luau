local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage.Framework
local Config = require(Framework.Config.Combat)
local Moves = require(Framework.Moves)
local Packets = require(Framework.Net.Packets)

local PlayerLink = {}

local PART_TIMEOUT = 10
local MESSAGES_PER_SECOND = 60
local WARN_RANGE = Config.Attack.WarnRange
local FROM_CLIENT = { "Act", "Claim", "Cancel" }

local entries = {}
local budgets = {}

local function spend(player: Player): boolean
	local now = os.clock()
	local budget = budgets[player] or { Left = MESSAGES_PER_SECOND, At = now }
	budgets[player] = budget
	budget.Left = math.min(MESSAGES_PER_SECOND, budget.Left + (now - budget.At) * MESSAGES_PER_SECOND)
	budget.At = now
	if budget.Left < 1 then
		return false
	end
	budget.Left -= 1
	return true
end

local function kitOf(player: Player): string
	local wanted = player:GetAttribute("Kit")
	return if Moves.Has(wanted) then wanted else Config.DefaultKit
end

local function isReady(model: Model): boolean
	local humanoid = model:WaitForChild("Humanoid", PART_TIMEOUT)
	local torso = model:WaitForChild("Torso", PART_TIMEOUT)
	if not humanoid or not torso then
		warn(`{model.Name} is not an R6 character. Set the avatar type to R6 in the game settings.`)
		return false
	end
	return model:IsDescendantOf(workspace) and (humanoid :: Humanoid).Health > 0
end

local function onCharacter(arena, player: Player, model: Model)
	if not isReady(model) or player.Character ~= model then
		return
	end
	local entry = arena.Roster:Add(model, kitOf(player), function(kind, message)
		Packets[kind].sendTo(message, player)
	end)
	entry.Player = player
	entries[player] = entry
end

local function onPlayer(arena, player: Player)
	player.CharacterAdded:Connect(function(model)
		onCharacter(arena, player, model)
	end)
	if player.Character then
		onCharacter(arena, player, player.Character)
	end
end

function PlayerLink.start(arena)
	for _, kind in FROM_CLIENT do
		Packets[kind].listen(function(message, player)
			local entry = entries[player]
			if entry and spend(player) then
				arena:Receive(entry, kind, message)
			end
		end)
	end
	arena.Roster.Left:Connect(function(entry)
		if entry.Player and entries[entry.Player] == entry then
			entries[entry.Player] = nil
		end
	end)
	arena.Shown:Connect(function(message)
		for player, entry in entries do
			if entry.Id ~= message.By and entry.Id ~= message.Target then
				Packets.Show.sendTo(message, player)
			end
		end
	end)

	arena.Swung:Connect(function(message)
		local from = arena.Roster.Entries[message.By]
		if not from then
			return
		end
		for player, entry in entries do
			if entry ~= from and (entry.Root.Position - from.Root.Position).Magnitude <= WARN_RANGE then
				Packets.Swing.sendTo(message, player)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		entries[player] = nil
		budgets[player] = nil
	end)
	Players.PlayerAdded:Connect(function(player)
		onPlayer(arena, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, arena, player)
	end
end

return PlayerLink
