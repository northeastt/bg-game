local Signal = require(script.Parent.Parent.Packages.Signal)

local StatusSet = {}
StatusSet.__index = StatusSet

local KEEP_TIME = 2

function StatusSet.new(now: () -> number)
	return setmetatable({
		Added = Signal.new(),
		Removed = Signal.new(),
		now = now,
		spans = {},
		shown = {},
	}, StatusSet)
end

function StatusSet:Find(name: string, at: number, slack: number?)
	local spans = self.spans[name]
	if not spans then
		return nil
	end
	for index = #spans, 1, -1 do
		local span = spans[index]
		if span.From <= at and at + (slack or 0) < span.Until then
			return span
		end
	end
	return nil
end

function StatusSet:HasAt(name: string, at: number, slack: number?): boolean
	return self:Find(name, at, slack) ~= nil
end

function StatusSet:Has(...: string): boolean
	local now = self.now()
	for index = 1, select("#", ...) do
		if self:Find((select(index, ...)), now) then
			return true
		end
	end
	return false
end

function StatusSet:Value(name: string): any
	local span = self:Find(name, self.now())
	return span and span.Value
end

function StatusSet:LastEnd(...: string): number
	local last = -math.huge
	for index = 1, select("#", ...) do
		for _, span in self.spans[(select(index, ...))] or {} do
			last = math.max(last, span.Until)
		end
	end
	return last
end

function StatusSet:HadBetween(name: string, from: number, till: number): boolean
	for _, span in self.spans[name] or {} do
		if span.From <= till and span.Until > from then
			return true
		end
	end
	return false
end

function StatusSet:Span(name: string, from: number, till: number, value: any, source: any)
	local spans = self.spans[name]
	if not spans then
		spans = {}
		self.spans[name] = spans
	end
	table.insert(spans, { From = from, Until = till, Value = value, Source = source })
	self:Refresh(name)
end

function StatusSet:Add(name: string, duration: number?, value: any, source: any)
	local now = self.now()
	self:Span(name, now, now + (duration or math.huge), value, source)
end

function StatusSet:Cut(name: string, at: number)
	local spans = self.spans[name]
	if not spans then
		return
	end
	for index = #spans, 1, -1 do
		local span = spans[index]
		if span.From >= at then
			table.remove(spans, index)
		elseif span.Until > at then
			span.Until = at
		end
	end
	self:Refresh(name)
end

function StatusSet:Remove(name: string)
	self:Cut(name, self.now())
end

function StatusSet:Undo(source: any, name: string?)
	local touched = {}
	for key, spans in self.spans do
		if name and key ~= name then
			continue
		end
		for index = #spans, 1, -1 do
			if spans[index].Source == source then
				table.remove(spans, index)
				touched[key] = true
			end
		end
	end
	for key in touched do
		self:Refresh(key)
	end
end

function StatusSet:Refresh(name: string)
	local span = self:Find(name, self.now())
	if (span ~= nil) == (self.shown[name] == true) then
		return
	end
	if span then
		self.shown[name] = true
		self.Added:Fire(name, span.Value)
	else
		self.shown[name] = nil
		self.Removed:Fire(name)
	end
end

function StatusSet:Step()
	local oldest = self.now() - KEEP_TIME
	local names = {}
	for name, spans in self.spans do
		for index = #spans, 1, -1 do
			if spans[index].Until <= oldest then
				table.remove(spans, index)
			end
		end
		table.insert(names, name)
	end
	for _, name in names do
		self:Refresh(name)
	end
end

return StatusSet
