local Exchange = {}

function Exchange.comesFirst(strike, other): boolean
	if strike.ContactAt ~= other.ContactAt then
		return strike.ContactAt < other.ContactAt
	elseif strike.StartedAt ~= other.StartedAt then
		return strike.StartedAt < other.StartedAt
	end
	return strike.By < other.By
end

return Exchange
