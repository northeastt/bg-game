local Cleanup = {}
Cleanup.__index = Cleanup

local function release(item)
	local kind = typeof(item)
	if kind == "function" then
		item()
	elseif kind == "Instance" then
		item:Destroy()
	elseif item.Disconnect then
		item:Disconnect()
	end
end

function Cleanup.new()
	return setmetatable({ items = {} }, Cleanup)
end

function Cleanup:Add(item)
	table.insert(self.items, item)
	return item
end

function Cleanup:Run()
	local items = self.items
	self.items = {}
	for index = #items, 1, -1 do
		release(items[index])
	end
end

return Cleanup
