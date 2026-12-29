local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Packets = require(ReplicatedStorage:WaitForChild("Framework").Net.Packets)

local Link = {}

local FROM_SERVER = { "Refused", "Landed", "Struck", "Swing", "Show", "Status" }

local receiver = nil

for _, kind in FROM_SERVER do
	Packets[kind].listen(function(message)
		if receiver then
			receiver(kind, message)
		end
	end)
end

function Link.bind(handler: (kind: string, message: any) -> ()): () -> ()
	receiver = handler
	return function()
		if receiver == handler then
			receiver = nil
		end
	end
end

function Link.send(kind: string, message)
	if kind == "Act" then
		message.Move = message.Move or 0
	end
	Packets[kind].send(message)
end

return Link
