local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")

local Compare = {}

local RIG = "tsb ref"
local SAVES = "AnimSaves"
local FADE = 0.1
local STEPS = 4
local ACTION = Enum.AnimationPriority.Action

local HOLD = "WeaponHold"
local HANDLE = "Handle"
local HOLD_C0 = CFrame.new(0, -0.950055838, 0.0205616951, -1, 0, 0, 0, 0, -1, 0, -1, 0)
local HOLD_C1 = CFrame.new(0, 0, -0.0185792446)
local HANDLE_C0 = CFrame.new(0, -1, 0)
local BLADE = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, -1, 0, -1, 0)

local TEXT = { [true] = "Blade Master M1s  [X]", [false] = "Your M1s  [X]" }

local isOn = false

local function lengthOf(sequence: KeyframeSequence): number
	local length = 0
	for _, keyframe in sequence:GetKeyframes() do
		length = math.max(length, (keyframe :: Keyframe).Time)
	end
	return length
end

local function isSwing(item: Instance): boolean
	return item:IsA("KeyframeSequence") and item:FindFirstChild(HOLD, true) ~= nil
end

local function fitToSword(sequence: KeyframeSequence): KeyframeSequence
	local copy = sequence:Clone()
	for _, pose in copy:GetDescendants() do
		if pose:IsA("Pose") and pose.Name == HOLD then
			pose.Name = HANDLE
			pose.CFrame = HANDLE_C0:Inverse() * HOLD_C0 * pose.CFrame * HOLD_C1:Inverse() * BLADE
		end
	end
	return copy
end

local function findSwings(): { KeyframeSequence }
	local rig = workspace:FindFirstChild(RIG)
	local saves = rig and rig:FindFirstChild(SAVES)
	local swings = {}
	for _, item in if saves then saves:GetChildren() else {} do
		if isSwing(item) then
			table.insert(swings, item)
		end
	end
	table.sort(swings, function(a, b)
		return lengthOf(a) < lengthOf(b)
	end)
	return swings
end

local function loadTracks(animator: Animator): { [string]: AnimationTrack }?
	local swings = findSwings()
	if #swings ~= STEPS then
		warn(`Compare needs {STEPS} sword clips in Workspace["{RIG}"].{SAVES}, found {#swings}`)
		return nil
	end
	local tracks = {}
	for step, sequence in swings do
		local animation = Instance.new("Animation")
		animation.AnimationId = KeyframeSequenceProvider:RegisterKeyframeSequence(fitToSword(sequence))
		local track = animator:LoadAnimation(animation)
		track.Priority = ACTION
		track.Looped = false
		tracks[`Basic{step}`] = track
	end
	return tracks
end

local function makeLabel(): (ScreenGui, TextLabel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Compare"
	gui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, 12)
	label.Size = UDim2.fromOffset(240, 32)
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.BackgroundTransparency = 0.45
	label.BorderSizePixel = 0
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 16
	label.FontFace = Font.fromName("Montserrat", Enum.FontWeight.SemiBold)
	label.Parent = gui
	return gui, label
end

function Compare.attach(character, input)
	local clips = character.Clips
	local play, stop = clips.Play, clips.Stop
	local tracks = nil

	function clips:Play(name: string, options)
		local track = isOn and tracks and tracks[name]
		if not track or track.Length == 0 then
			return play(self, name, options)
		end
		track:Play(FADE)
		if options.From and options.From > 0 then
			track.TimePosition = options.From
		end
		return track
	end

	function clips:Stop(name: string, fade: number?)
		stop(self, name, fade)
		local track = tracks and tracks[name]
		if track and track.IsPlaying then
			track:Stop(math.max(fade or FADE, FADE))
		end
	end

	local gui, label = makeLabel()
	local function refresh()
		if isOn and not tracks then
			tracks = loadTracks(clips.Animator)
			isOn = tracks ~= nil
		end
		label.Text = TEXT[isOn]
	end
	refresh()
	gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")

	character.Cleanup:Add(input:OnPressed("Compare", function()
		isOn = not isOn
		refresh()
	end))
	character.Cleanup:Add(gui)
end

return Compare
