local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local DamageNumbers = {}

local MAX_DISTANCE = 120
local SIZE = 0.7
local DIGIT_WIDTH = 18
local POP_TIME = 0.18
local BURST_TIME = 0.16
local SETTLE_TIME = 0.09
local IMPACT_HOLD_TIME = 0.2
local HOLD_TIME = 0.45
local FLOAT_TIME = 1.65
local LIFETIME = BURST_TIME + IMPACT_HOLD_TIME + FLOAT_TIME + 0.35

local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
local TEXT_COLOR = Color3.fromRGB(255, 54, 54)
local STROKE_COLOR = Color3.fromRGB(7, 0, 0)
local GRADIENT = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(25, 0, 0)),
	ColorSequenceKeypoint.new(0.38, Color3.fromRGB(255, 34, 34)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(95, 0, 0)),
})

local CENTER = Vector2.new(0.5, 0.5)
local MIDDLE = UDim2.fromScale(0.5, 0.5)

local Style, Direction = Enum.EasingStyle, Enum.EasingDirection
local random = Random.new()

local function tween(item: Instance, time: number, style, direction, goal): Tween
	local result = TweenService:Create(item, TweenInfo.new(time, style, direction), goal)
	result:Play()
	return result
end

local function addDigit(container: Frame, digit: string, index: number, count: number)
	local label = Instance.new("TextLabel")
	label.Name = "Digit"
	label.AnchorPoint = CENTER
	label.BackgroundTransparency = 1
	label.FontFace = FONT
	label.Text = digit
	label.TextColor3 = TEXT_COLOR
	label.TextScaled = true
	label.TextStrokeColor3 = STROKE_COLOR
	label.TextStrokeTransparency = 0.18
	label.Rotation = random:NextNumber(-4, 4)
	label.Size = UDim2.fromOffset(12, 18)
	label.Position = MIDDLE

	local gradient = Instance.new("UIGradient")
	gradient.Color = GRADIENT
	gradient.Rotation = 90
	gradient.Parent = label
	label.Parent = container

	local offset = (index - (count + 1) / 2) * DIGIT_WIDTH + random:NextNumber(-3, 3)
	tween(label, POP_TIME, Style.Back, Direction.Out, {
		Position = UDim2.new(0.5, offset, 0.5, random:NextNumber(-8, -3)),
		Size = UDim2.fromOffset(20, 26),
		Rotation = random:NextNumber(-8, 8),
	})
	task.delay(HOLD_TIME, function()
		if label.Parent then
			tween(label, FLOAT_TIME - HOLD_TIME, Style.Quad, Direction.In, {
				TextTransparency = 1,
				TextStrokeTransparency = 1,
				Position = label.Position + UDim2.fromOffset(0, -10),
				Size = UDim2.fromOffset(17, 22),
			})
		end
	end)
end

local function addAnchor(position: Vector3): Part
	local anchor = Instance.new("Part")
	anchor.Name = "DamageNumber"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.1
	anchor.Position = position
	anchor.Parent = workspace
	return anchor
end

local function addBillboard(anchor: Part, text: string): UIScale
	local billboard = Instance.new("BillboardGui")
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = MAX_DISTANCE
	billboard.Size = UDim2.fromOffset(math.max(44, #text * 24), 34)
	billboard.Adornee = anchor

	local container = Instance.new("Frame")
	container.Name = "Digits"
	container.AnchorPoint = CENTER
	container.BackgroundTransparency = 1
	container.Position = MIDDLE
	container.Size = UDim2.fromScale(1, 1)
	container.Parent = billboard

	local scale = Instance.new("UIScale")
	scale.Scale = 0.62 * SIZE
	scale.Parent = container
	billboard.Parent = anchor
	for index = 1, #text do
		addDigit(container, string.sub(text, index, index), index, #text)
	end
	return scale
end

local function around(angle: number, radius: number, height: number): Vector3
	return Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
end

function DamageNumbers.show(root: BasePart, amount: number)
	local rounded = math.floor(amount + 0.5)
	if rounded <= 0 then
		return
	end

	local angle = random:NextNumber(0, math.pi * 2)
	local start = root.Position + around(angle, random:NextNumber(0.35, 1.05), random:NextNumber(1.65, 2.65))
	local burstAngle = angle + random:NextNumber(-0.55, 0.55)
	local burst = around(burstAngle, random:NextNumber(2.25, 2.75), random:NextNumber(0.18, 0.36))
	local flat = burst * Vector3.new(1, 0, 1)
	local settled = start + burst - flat * 0.2 - Vector3.yAxis * random:NextNumber(0.06, 0.12)
	local drift = flat * 0.24 + Vector3.yAxis * random:NextNumber(1.05, 1.35)

	local anchor = addAnchor(start)
	local scale = addBillboard(anchor, tostring(rounded))
	Debris:AddItem(anchor, LIFETIME)

	tween(scale, BURST_TIME, Style.Back, Direction.Out, { Scale = 1.26 * SIZE })
	tween(anchor, BURST_TIME, Style.Back, Direction.Out, { Position = start + burst }).Completed:Once(function()
		if not anchor.Parent then
			return
		end
		tween(anchor, SETTLE_TIME, Style.Quad, Direction.Out, { Position = settled })
		tween(scale, SETTLE_TIME, Style.Back, Direction.InOut, { Scale = 0.94 * SIZE })
		task.delay(IMPACT_HOLD_TIME, function()
			if anchor.Parent then
				tween(scale, POP_TIME, Style.Quad, Direction.Out, { Scale = SIZE })
				tween(anchor, FLOAT_TIME, Style.Sine, Direction.Out, { Position = settled + drift })
			end
		end)
	end)
end

return DamageNumbers
