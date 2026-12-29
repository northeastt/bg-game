local ByteNet = require(script.Parent.Parent.Packages.ByteNet)

local struct = ByteNet.struct
local uint32 = ByteNet.uint32
local vec3 = ByteNet.vec3

local function oneOf(names: { string })
	local indexOf = {}
	for index, name in names do
		indexOf[name] = index
	end
	return {
		write = function(name: string)
			ByteNet.uint8.write(indexOf[name] or 0)
		end,
		read = function(source: buffer, cursor: number)
			local index, size = ByteNet.uint8.read(source, cursor)
			return names[index], size
		end,
	}
end

local action = oneOf({ "Attack", "Skill", "Block", "SideDash", "BackDash", "FrontDash", "Evasive" })
local outcome = oneOf({
	"Hit",
	"Blocked",
	"Dodged",
	"Down",
	"Interrupted",
	"TooEarly",
	"TooLate",
	"OutOfPlace",
	"OutOfRange",
	"Gone",
})

local function packet(fields, reliability: string?)
	return ByteNet.definePacket({ value = struct(fields), reliabilityType = reliability or "reliable" })
end

return ByteNet.defineNamespace("Combat", function()
	return {
		Act = packet({
			Id = uint32,
			Action = action,
			Move = ByteNet.uint16,
			At = ByteNet.float64,
		}),
		Claim = packet({
			Id = uint32,
			Hit = ByteNet.uint8,
			At = ByteNet.float64,
			Position = vec3,
			Look = vec3,
			Targets = ByteNet.array(struct({ Id = uint32, Position = vec3, Guess = outcome })),
		}),
		Cancel = packet({ Id = uint32, At = ByteNet.float64 }),

		Refused = packet({ Id = uint32, Action = action, Reason = ByteNet.string }),
		Landed = packet({
			Id = uint32,
			Hit = ByteNet.uint8,
			Target = uint32,
			Outcome = outcome,
			IsClose = ByteNet.bool,
		}),
		Struck = packet({
			By = uint32,
			Move = ByteNet.uint16,
			Hit = ByteNet.uint8,
			Outcome = outcome,
			IsClose = ByteNet.bool,
			Direction = vec3,
		}),
		Swing = packet({ By = uint32, Move = ByteNet.uint16, At = ByteNet.float64 }),
		Status = packet({ Name = ByteNet.string, Duration = ByteNet.float32 }),
		Show = packet({
			By = uint32,
			Target = uint32,
			Move = ByteNet.uint16,
			Hit = ByteNet.uint8,
			Outcome = outcome,
			IsClose = ByteNet.bool,
		}, "unreliable"),
	}
end)
