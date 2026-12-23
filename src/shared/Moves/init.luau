local Schema = require(script.Schema)

local Moves = { ByIndex = {} }

local BASE = "Shared"
local KIT = "Kit"

local kits = {}

local function merge(base: any, change: any): any
	if change == nil then
		return base
	elseif type(base) ~= "table" or type(change) ~= "table" then
		return change
	end
	local result = table.clone(base)
	for key, value in change do
		if value == false then
			result[key] = nil
		else
			result[key] = merge(base[key], value)
		end
	end
	return result
end

local function freeze(value: any): any
	if type(value) == "table" and not table.isfrozen(value) then
		table.freeze(value)
		for _, child in value do
			freeze(child)
		end
	end
	return value
end

local function load(folder: Instance)
	local files = {}
	for _, module in folder:GetChildren() do
		if module:IsA("ModuleScript") then
			files[module.Name] = require(module) :: any
		end
	end
	return files
end

local function sortedKeys(map): { string }
	local keys = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

local function buildMove(kitName: string, name: string, shared, own)
	local function resolve(target: string)
		local base = shared[target] or {}
		local change = own[target] or {}
		local parent = change.Extends or base.Extends
		local move = if parent then resolve(parent) else {}
		return merge(merge(move, base), change)
	end

	local move = table.clone(resolve(name))
	move.Extends = nil
	move.Name = name
	move.Kit = kitName
	move.Hits = table.clone(move.Hits or {})
	for index, hit in move.Hits do
		if hit.Close then
			local plain = table.clone(hit)
			plain.Close = nil
			move.Hits[index] = merge(hit, { Close = merge(plain, hit.Close) })
		end
	end
	Schema.check(move)
	return move
end

local function buildKit(name: string, shared, own)
	local moves = merge(shared, own)
	moves[KIT] = nil
	for _, moveName in sortedKeys(moves) do
		local move = buildMove(name, moveName, shared, own)
		table.insert(Moves.ByIndex, move)
		move.Index = #Moves.ByIndex
		moves[moveName] = freeze(move)
	end

	local function find(moveName: string)
		return moves[moveName] or error(`Kit {name} names a missing move: {moveName}`, 0)
	end
	local kit = merge(shared[KIT], own[KIT] or {})
	kit.Name = name
	kit.Attack = table.clone(kit.Attack)
	kit.Skills = table.clone(kit.Skills)
	for step, moveName in kit.Attack do
		kit.Attack[step] = find(moveName)
	end
	for slot, moveName in kit.Skills do
		kit.Skills[slot] = find(moveName)
	end
	for _, role in { "Uptilt", "Downslam", "DashStrike" } do
		kit[role] = find(kit[role])
	end
	return freeze(kit)
end

function Moves.Kit(name: string)
	return kits[name] or error(`Unknown kit {name}`, 0)
end

function Moves.Has(name: any): boolean
	return kits[name] ~= nil
end

function Moves.Names(): { string }
	return sortedKeys(kits)
end

local shared = load(script[BASE])
local folders = {}
for _, folder in script:GetChildren() do
	if folder:IsA("Folder") and folder.Name ~= BASE then
		folders[folder.Name] = folder
	end
end
for _, name in sortedKeys(folders) do
	kits[name] = buildKit(name, shared, load(folders[name]))
end

return Moves
