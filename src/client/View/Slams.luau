local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Framework = ReplicatedStorage:WaitForChild("Framework")
local HitBox = require(Framework.Rules.HitBox)
local MapCast = require(Framework.Util.MapCast)

local Effects = require(script.Parent.Effects)

local Slams = {}

local TAG = "Fighter"
local GROUND_PROBE = -Vector3.yAxis * 20
local STANDING = 3.8
local STEP = 4
local LONGEST_FALL = 0.5

local function groundCast(model: Model): RaycastParams
	local params = MapCast.params(model)
	if params.FilterType == Enum.RaycastFilterType.Exclude then
		params:AddToFilter(CollectionService:GetTagged(TAG))
	end
	return params
end

function Slams.follow(move, model: Model, elapsed: number, isGoing: () -> boolean): () -> ()
	local ground = move.Ground
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not ground or not root then
		return function() end
	end

	local params = groundCast(model)
	local lands = os.clock() + move.Hits[1].At - elapsed
	local step

	local function floorBelow(position: Vector3): RaycastResult?
		return workspace:Raycast(position, GROUND_PROBE, params)
	end

	local function burst()
		if not step.Connected then
			return
		end
		step:Disconnect()
		local look = HitBox.flat(root.CFrame.LookVector)
		local below = floorBelow(root.Position)
		local ahead = floorBelow(root.Position + look * ground.Ahead)
		if ahead and below and math.abs(ahead.Position.Y - below.Position.Y) > STEP then
			ahead = below
		end
		local floor = ahead or below
		if floor then
			Effects.play(ground.Effect, CFrame.lookAlong(floor.Position, look))
		end
	end

	step = RunService.Heartbeat:Connect(function()
		local late = os.clock() - lands
		if not isGoing() or not root.Parent or late > LONGEST_FALL then
			step:Disconnect()
		elseif late >= 0 then
			local below = floorBelow(root.Position)
			if below and below.Distance <= STANDING then
				burst()
			end
		end
	end)
	return burst
end

return Slams
