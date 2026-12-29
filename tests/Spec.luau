return function(Framework)
	local AimRules = require(Framework.Rules.AimRules)
	local CameraRules = require(Framework.Rules.CameraRules)
	local Combo = require(Framework.Rules.Combo)
	local DashRules = require(Framework.Rules.DashRules)
	local Fighter = require(Framework.Combat.Fighter)
	local Gate = require(Framework.Rules.Gate)
	local Exchange = require(Framework.Rules.Exchange)
	local HitBox = require(Framework.Rules.HitBox)
	local JumpFatigue = require(Framework.Rules.JumpFatigue)
	local MoveRules = require(Framework.Rules.MoveRules)
	local Moves = require(Framework.Moves)
	local Schema = require(Framework.Moves.Schema)
	local ShakeRules = require(Framework.Rules.ShakeRules)
	local StatusSet = require(Framework.Rules.StatusSet)
	local Timeline = require(Framework.Rules.Timeline)
	local Verdict = require(Framework.Rules.Verdict)

	local passed, failures = 0, {}

	local function check(name: string, actual: any, expected: any, tolerance: number?)
		local isMatch = actual == expected
		if tolerance and type(actual) == "number" then
			isMatch = math.abs(actual - expected) <= tolerance
		end
		if isMatch then
			passed += 1
		else
			table.insert(failures, `{name}: expected {expected}, got {actual}`)
		end
	end

	local function within(name: string, value: number, low: number, high: number)
		if value >= low - 1e-6 and value <= high + 1e-6 then
			passed += 1
		else
			table.insert(failures, `{name}: {value} is outside {low} to {high}`)
		end
	end

	local now = 0
	local function clock(): number
		return now
	end

	local function fighterWith(...: string)
		now = 0
		local fighter = Fighter.new(1, Moves.Kit("Ulquiorra"), clock)
		for index = 1, select("#", ...) do
			fighter.Status:Add((select(index, ...)))
		end
		return fighter
	end

	local function statusWith(...: string)
		return fighterWith(...).Status
	end

	local function dashResult(direction: string, ...: string): string
		local fighter = fighterWith(...)
		local isAllowed, reason = Gate.check(fighter, DashRules.action(direction, fighter.Status), 0)
		return if isAllowed then "yes" else reason :: string
	end

	check("side dash starts at 185", DashRules.speedAt("Left", 0), 185, 1e-3)
	check("side dash at 0.1 s", DashRules.speedAt("Left", 0.1), 100.4, 0.1)
	check("side dash at 0.2 s", DashRules.speedAt("Left", 0.2), 50.8, 0.1)
	check("side dash at 0.3 s", DashRules.speedAt("Right", 0.3), 26.8, 0.1)
	check("side dash ends at 18.5", DashRules.speedAt("Right", 0.475), 18.5, 1e-3)
	local function distance(direction: string, time: number): number
		local travelled = 0
		for tick = 0, math.round(time * 1000) - 1 do
			travelled += DashRules.speedAt(direction, (tick + 0.5) / 1000) / 1000
		end
		return travelled
	end
	within("side dash distance", distance("Left", 0.475), 28, 35)
	check("front dash distance", distance("Forward", 0.653), 46.4, 0.2)
	check("back dash distance", distance("Back", 0.49), 26.5, 0.2)
	within("front dash top speed", DashRules.speedAt("Forward", 0), 155, 165)
	check("front dash at 0.2 s", DashRules.speedAt("Forward", 0.2), 89.2, 0.1)
	check("front dash ends near 22", DashRules.speedAt("Forward", 0.653), 22.1, 0.1)
	check("back dash settles at 10", DashRules.speedAt("Back", 0.6), 10, 1e-3)

	local NORTH, EAST, SOUTH = Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)
	check("front dash starts where you walk", DashRules.aim(nil, NORTH, EAST), EAST)
	check("front dash starts where you look when still", DashRules.aim(nil, NORTH, Vector3.zero), NORTH)
	check("walking sideways does not bend a front dash", DashRules.aim(NORTH, NORTH, EAST), NORTH)
	check("walking back does not reverse a front dash", DashRules.aim(NORTH, NORTH, SOUTH), NORTH)
	check("shift lock aims a front dash", DashRules.aim(NORTH, NORTH, SOUTH, EAST), EAST)
	check("a front dash cannot be turned", MoveRules.canTurn(statusWith("Lunging")), false)
	check("the camera can turn a front dash", MoveRules.canTurn(statusWith("Lunging"), true), true)
	check("free to turn otherwise", MoveRules.canTurn(statusWith()), true)

	check("free side dash", dashResult("Left"), "yes")
	check("side dash on cooldown", dashResult("Left", "SideDashCooldown"), "SideDashCooldown")
	check("side dash during block", dashResult("Left", "Blocking"), "yes")
	check("side dash through endlag", dashResult("Left", "Endlag"), "yes")
	check("stun blocks side dash", dashResult("Left", "Stunned"), "Stunned")
	check("dashing blocks another dash", dashResult("Back", "Dashing"), "Dashing")
	check("evasive ignores dash cooldown", dashResult("Left", "Ragdolled", "SideDashCooldown"), "yes")
	check("evasive has its own cooldown", dashResult("Left", "Ragdolled", "EvasiveCooldown"), "Ragdolled")
	check("evasive does not break stun", dashResult("Left", "Ragdolled", "Stunned"), "Stunned")
	check("no forward evasive", dashResult("Forward", "Ragdolled"), "Ragdolled")

	check("no input dashes forward", MoveRules.direction(Vector2.zero), "Forward")
	check("W+D dashes right", MoveRules.direction(Vector2.new(0.7071, 0.7071)), "Right")
	check("S+A dashes left", MoveRules.direction(Vector2.new(-0.7071, -0.7071)), "Left")
	check("S dashes back", MoveRules.direction(Vector2.new(0, -1)), "Back")
	local toRight = MoveRules.toCameraFrame(Vector3.new(1, 0, 0), Vector3.new(0, -0.5, -1))
	check("camera frame right", toRight.X, 1, 1e-4)
	check("camera frame forward", toRight.Y, 0, 1e-4)

	local running = Vector2.new(0, 1)
	check("strafe does not sprint", MoveRules.wantsSprint(Vector2.new(1, 0), 14, statusWith()), false)
	check("forward sprints", MoveRules.wantsSprint(running, 14, statusWith()), true)
	check("no sprint while attacking", MoveRules.wantsSprint(running, 14, statusWith("Attacking")), false)
	check("walk speed", MoveRules.walkSpeed(false, 1, statusWith()), 14)
	check("run speed", MoveRules.walkSpeed(true, 1, statusWith()), 23.25)
	check("backpedal speed", MoveRules.walkSpeed(false, -1, statusWith()), 12.5)
	check("rooted speed", MoveRules.walkSpeed(true, 1, statusWith("Rooted")), 0)
	check("stun slows, not freezes", MoveRules.walkSpeed(false, 1, statusWith("Stunned")), 0.32)
	check("slowest hold wins", MoveRules.walkSpeed(false, 1, statusWith("Blocking", "Endlag")), 0)
	check("block speed", MoveRules.walkSpeed(false, 1, statusWith("Blocking")), 4)
	check("walk clip rate", MoveRules.clipSpeed("Walk", 13.5), 1, 1e-4)
	local jumpSpeed = MoveRules.jumpSpeed(7.2, 196.2)
	check("jump speed", jumpSpeed, 53.15, 0.01)
	check("normal jump is left alone", MoveRules.capRise(jumpSpeed + 1, jumpSpeed), jumpSpeed + 1, 1e-4)
	check("doubled jump is capped", MoveRules.capRise(jumpSpeed * 2, jumpSpeed), jumpSpeed, 1e-4)
	check("falling is left alone", MoveRules.capRise(-30, jumpSpeed), -30)
	check("soft landing", MoveRules.landing(-30).Weight, 0.5)
	check("heavy landing", MoveRules.landing(-120).Clip, "LandHeavy")

	local fatigue = JumpFatigue.new()
	local locks = {}
	for jump = 1, 8 do
		local _, lockTime = fatigue:Jumped(jump * 0.5)
		locks[jump] = lockTime
	end
	check("seventh quick jump is free", locks[7], nil)
	check("eighth quick jump locks for 2 s", locks[8], 2)
	check("resting resets jump height", (fatigue:Jumped(10)), 7.2)

	now = 0
	local status = StatusSet.new(clock)
	local added, removed = 0, 0
	status.Added:Connect(function()
		added += 1
	end)
	status.Removed:Connect(function()
		removed += 1
	end)
	status:Add("Stunned", 1)
	now = 0.5
	status:Add("Stunned", 1)
	now = 1.2
	status:Step()
	check("overlapping stun extends", status:Has("Stunned"), true)
	now = 1.5
	status:Step()
	check("stun ends at the later time", status:Has("Stunned"), false)
	check("one start signal", added, 1)
	check("one end signal", removed, 1)
	check("the past is still known", status:HasAt("Stunned", 1.4), true)
	check("before it started", status:HasAt("Stunned", -0.1), false)
	status:Span("Blocking", 1, math.huge, nil, 7)
	status:Cut("Blocking", 1.4)
	check("cut keeps the earlier part", status:HasAt("Blocking", 1.3), true)
	check("cut ends the later part", status:HasAt("Blocking", 1.45), false)
	status:Add("SideDashCooldown", 2, nil, 9)
	status:Add("Dashing", 2, nil, 9)
	status:Add("Endlag", 2, nil, 8)
	status:Undo(9)
	check("undo removes the whole action", status:Has("SideDashCooldown", "Dashing"), false)
	check("undo leaves other actions", status:Has("Endlag"), true)

	local kit = Moves.Kit("Ulquiorra")
	now = 10
	local puncher = Fighter.new(2, kit, clock)
	local steps = {}
	for index = 1, 5 do
		steps[index] = Combo.next(puncher, now)
		puncher.LastAttack = { Step = steps[index], StartedAt = now }
		now += 0.36
	end
	check("combo runs 1 2 3 4 1", table.concat(steps, " "), "1 2 3 4 1")
	now += 1.31
	check("combo resets after a pause", Combo.next(puncher, now), 1)
	puncher.LastAttack = { Step = 2, StartedAt = now }
	check("combo goes on", Combo.next(puncher, now + 1), 3)
	puncher.Status:Span("Stunned", now + 0.1, now + 0.9)
	check("being stunned restarts it", Combo.next(puncher, now + 1), 1)
	check("a later stun does not count yet", Combo.next(puncher, now + 0.05), 3)
	check("jump held on hit 4", Combo.pick(kit, 4, 3, true), kit.Uptilt)
	check("in the air on hit 4", Combo.pick(kit, 4, 6, true), kit.Downslam)
	check("plain hit 4", Combo.pick(kit, 4, 3, false), kit.Attack[4])
	check("jump held on hit 2", Combo.pick(kit, 2, 3, true), kit.Attack[2])
	check("uptilt counts as hit 4", Combo.stepOf(kit, kit.Uptilt), 4)

	local swinger = Fighter.new(3, kit, clock)
	now = 20
	local first = kit.Attack[1]
	local contactAt = now + first.Hits[1].At
	local blockAt = now + first.Opens.Block
	local nextAt = now + first.Opens.Attack
	local freeAt = contactAt + first.Endlag.Blocked
	swinger.Swing = Timeline.start(1, first, now)
	check("side dash opens at once", (Gate.check(swinger, "SideDash", now)), true)
	check("block waits for the hit", (Gate.check(swinger, "Block", contactAt)), false)
	check("block opens after it", (Gate.check(swinger, "Block", blockAt + 0.001)), true)
	check("next swing waits for the beat", (Gate.check(swinger, "Attack", nextAt - 0.01)), false)
	check("slack forgives a small early start", (Gate.check(swinger, "Attack", nextAt - 0.04, 0.05)), true)
	swinger.Swing.Outcome = "Blocked"
	Timeline.finish(swinger, swinger.Swing, contactAt, contactAt)
	check("a blocked hit delays the next", select(2, Gate.check(swinger, "Attack", freeAt - 0.01)), "Endlag")
	check("only for its endlag", (Gate.check(swinger, "Attack", freeAt + 0.01)), true)

	local box = kit.Attack[1].Hits[1].Box
	local ahead = Vector3.new(0, 0, -1)
	check("target in front", HitBox.contains(Vector3.zero, ahead, box, Vector3.new(0, 0, -5)), true)
	check("target too far", HitBox.contains(Vector3.zero, ahead, box, Vector3.new(0, 0, -7.2)), false)
	check("target behind", HitBox.contains(Vector3.zero, ahead, box, Vector3.new(0, 0, 3)), false)
	check("looking up does not tilt it", HitBox.contains(Vector3.zero, Vector3.new(0, 0.9, -0.4), box, Vector3.new(0, 0, -5)), true)
	check("path distance", HitBox.distanceToPath(Vector3.new(5, 3, 0), Vector3.zero, Vector3.new(10, 0, 0)), 3, 1e-4)

	local plain = kit.Attack[1].Hits[1]
	local function blocker(look: Vector3)
		return { Position = Vector3.zero, Look = look, IsBlocking = true }
	end
	check("block in front", Verdict.of(plain, Vector3.new(0, 0, -5), blocker(ahead)), "Blocked")
	check("downslam goes through block", Verdict.of(kit.Downslam.Hits[1], Vector3.new(0, 5, -5), blocker(ahead)), "Hit")
	check("block from behind fails", Verdict.of(plain, Vector3.new(0, 0, 5), blocker(ahead)), "Hit")
	check("immune dodges", Verdict.of(plain, Vector3.zero, { Position = Vector3.zero, Look = ahead, IsImmune = true }), "Dodged")
	check("ragdolled is not hit", Verdict.of(plain, Vector3.zero, { Position = Vector3.zero, Look = ahead, IsRagdolled = true }), "Down")

	for _, name in Moves.Names() do
		local other = Moves.Kit(name)
		check(`{name} has four hits`, #other.Attack, 4)
		local gap = 0
		local stringTime = other.Attack[1].Hits[1].At
		for step = 1, 3 do
			local move = other.Attack[step]
			local hit = move.Hits[1]
			local nextGap = move.Opens.Attack - hit.At + other.Attack[step + 1].Hits[1].At
			within(`{name} hit {step} swing`, move.Opens.Attack, 0.3, 0.55)
			within(`{name} hit {step} contact`, hit.At, 0.15, 0.4)
			within(`{name} hit {step} stun`, hit.Stun, 0.8, 0.85)
			local blockCost = hit.At + move.Endlag.Blocked - move.Opens.Attack
			within(`{name} hit {step} blocked slows the next`, blockCost, 0.02, 0.09)
			check(`{name} hit {step} links into {step + 1}`, nextGap < hit.Stun - 0.15, true)
			check(`{name} gap after hit {step} is wider than the first`, step == 1 or nextGap > gap, true)
			check(`{name} hit {step} has no jump before the next swing`, move.Opens.Jump >= move.Opens.Attack, true)
			gap = if step == 1 then nextGap else gap
			stringTime += nextGap
		end
		within(`{name} first click to hit 4`, stringTime, 1.35, 1.85)
		for step, move in other.Attack do
			within(`{name} hit {step} whoosh before contact`, move.Whoosh.Lead, 0.04, 0.09)
		end
		within(`{name} hit 4 contact`, other.Attack[4].Hits[1].At, 0.2, 0.42)
		within(`{name} missed hit 4`, other.Attack[4].Endlag.Whiff, 0.7, 0.8)
	end
	check("kits override only what they name", kit.Attack[2].Hits[1].Box.Size, Vector3.new(6, 6, 6.8))
	check("hit 4 swaps stun for ragdoll", kit.Attack[4].Hits[1].Stun, nil)
	check("close dash keeps the box", kit.DashStrike.Hits[1].Close.Box, kit.DashStrike.Hits[1].Box)
	local typo = table.clone(kit.Attack[1])
	typo.Index = nil
	typo.Damge = 5
	local isValid, message = pcall(Schema.check, typo)
	check("a typo is caught", isValid, false)
	check("and named", string.find(tostring(message), "Damge", 1, true) ~= nil, true)

	check("target ahead scores", AimRules.score(ahead, ahead * 10), 0.05, 1e-3)
	check("target behind is ignored", AimRules.score(ahead, ahead * -10), nil)
	check("small gains do not switch", AimRules.pick({ a = 0.5, b = 0.45 }, "a"), "a")
	check("large gains switch", AimRules.pick({ a = 0.5, b = 0.3 }, "a"), "b")
	local look = ahead
	local target = Vector3.new(20, 0, -10)
	for _ = 1, 240 do
		look = AimRules.steer(look, target, 1 / 60)
	end
	check("lock-on settles in the rest zone", math.deg(look:Angle(target)) <= 7.01, true)
	check("lock-on look stays unit length", look.Magnitude, 1, 1e-3)

	check("shake starts still", ShakeRules.envelope(0, 0.2), 0)
	check("shake ends still", ShakeRules.envelope(0.2, 0.2), 0)

	local rootFrame = CFrame.new(5, 3, -2) * CFrame.Angles(0.4, 2.1, -0.3)
	local standingEye = CameraRules.target(Vector3.new(0, 1.5, 0))
	check("standing camera sits just over the head", standingEye.Y, 1.75, 1e-3)
	local lunge = CameraRules.target(Vector3.new(1.2, 0.6, -2))
	local free = CameraRules.toCameraOffset(lunge, rootFrame, nil)
	check("camera lands on the head", (rootFrame:VectorToWorldSpace(Vector3.new(0, 1.5, 0) + free) - lunge).Magnitude, 0, 1e-3)
	local view = CFrame.Angles(0, -1.3, 0) * CFrame.Angles(-0.5, 0, 0)
	local locked = CameraRules.toCameraOffset(lunge, rootFrame, view)
	local shown = rootFrame:VectorToWorldSpace(Vector3.new(0, 1.5, 0))
		+ view.RightVector * locked.X
		+ view.UpVector * locked.Y
		+ view.LookVector * locked.Z
	check("shift lock lands on the head too", (shown - lunge).Magnitude, 0, 1e-3)
	local function glide(steps, seconds)
		local place, speed, furthest = standingEye, Vector3.zero, 0
		for _ = 1, steps do
			place, speed = CameraRules.follow(place, speed, lunge, seconds / steps)
			furthest = math.max(furthest, (place - standingEye).Magnitude)
		end
		return place, furthest
	end
	check("camera glides the same at any frame rate", (glide(6, 0.2) - glide(48, 0.2)).Magnitude, 0, 1e-3)
	local settled, furthest = glide(180, 3)
	check("camera settles on the head", (settled - lunge).Magnitude, 0, 1e-3)
	check("camera never swings past the head", furthest <= (lunge - standingEye).Magnitude + 1e-3, true)

	local early = { ContactAt = 1, StartedAt = 0.7, By = 2 }
	local late = { ContactAt = 1.1, StartedAt = 0.6, By = 1 }
	check("the earlier contact comes first", Exchange.comesFirst(early, late), true)
	check("not the earlier press", Exchange.comesFirst(late, early), false)
	local tied = { ContactAt = 1, StartedAt = 0.8, By = 1 }
	check("a tie goes to the earlier press", Exchange.comesFirst(early, tied), true)

	local Cleanup = require(Framework.Util.Cleanup)
	local DashConfig = require(Framework.Config.Dash)
	local HitMotion = require(Framework.Motion.HitMotion)
	local Ragdoll = require(Framework.Motion.Ragdoll)
	local Signal = require(Framework.Packages.Signal)
	local stage = Instance.new("Folder")
	stage.Name = "CollideCheck"
	stage.Parent = workspace
	local stageAt = Vector3.new(4000, 500, -4000)

	local function block(name: string, size: Vector3, parent: Instance, isSolid: boolean)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CanCollide = isSolid
		part.Parent = parent
		return part
	end

	local function bodyAt(position: Vector3)
		local model = Instance.new("Model")
		local root = block("HumanoidRootPart", Vector3.new(2, 2, 1), model, false)
		root.CFrame = CFrame.new(position)
		local torso = block("Torso", Vector3.new(2, 2, 1), model, true)
		local function join(name: string, from: BasePart, to: BasePart, offset: Vector3)
			to.CFrame = from.CFrame + offset
			local motor = Instance.new("Motor6D")
			motor.Name = name
			motor.Part0 = from
			motor.Part1 = to
			motor.C0 = CFrame.new(offset)
			motor.Parent = from
		end
		join("RootJoint", root, torso, Vector3.zero)
		join("Neck", torso, block("Head", Vector3.new(2, 1, 1), model, true), Vector3.yAxis * 1.5)
		for index, side in { "Left", "Right" } do
			local limb = Vector3.new(1, 2, 1)
			local across = Vector3.xAxis * (index * 2 - 3)
			join(`{side} Shoulder`, torso, block(`{side} Arm`, limb, model, false), across * 1.5)
			join(`{side} Hip`, torso, block(`{side} Leg`, limb, model, false), across * 0.5 - Vector3.yAxis * 2)
		end
		local humanoid = Instance.new("Humanoid")
		humanoid.Parent = model
		model.Parent = stage
		Ragdoll.Build(model)
		local character = {
			Model = model,
			Humanoid = humanoid,
			Root = root,
			Status = StatusSet.new(clock),
			Cleanup = Cleanup.new(),
			Clips = { Play = function() end, Stop = function() end },
		}
		HitMotion.attach(character, { Struck = Signal.new() })
		return character, torso
	end

	local function isSolid(character): boolean
		HitMotion.settle(character)
		return character.Model.Torso.CollisionGroup == "Fighter"
	end

	local function isLimp(model: Model): boolean
		return not model.Torso.Neck.Enabled or model.RagdollRig.Torso.CanCollide or model.RagdollRig.Neck.Enabled
	end

	now = 0
	local floor = block("Floor", Vector3.new(60, 1, 60), stage, true)
	floor.CFrame = CFrame.new(stageAt - Vector3.yAxis * 0.5)
	local evader, evaderTorso = bodyAt(stageAt + Vector3.yAxis * 3)
	check("a standing fighter is solid", isSolid(evader), true)
	evader.Status:Add("Ragdolled", 3)
	check("a ragdoll goes limp", isLimp(evader.Model), true)
	evader.Root.CFrame = CFrame.new(stageAt + Vector3.yAxis * 0.45) * CFrame.Angles(math.pi / 2, 0, 0)
	evader.Root.AssemblyAngularVelocity = Vector3.new(9, 2, 0)
	DashRules.start({ Status = evader.Status }, "Evasive", now, 1)
	check("an evasive ends the ragdoll", isLimp(evader.Model), false)
	check("an evasive stands the body up", evader.Root.CFrame.UpVector.Y, 1, 1e-3)
	check("an evasive clears the floor", evaderTorso.Position.Y - 1 - stageAt.Y, 2, 1e-2)
	check("an evasive brings the limbs along", (evader.Model["Left Leg"].Position - evaderTorso.Position).Magnitude, 2.062, 1e-2)
	check("an evasive stops the spin", evader.Root.AssemblyAngularVelocity.Magnitude, 0, 1e-3)
	check("an evasive passes through fighters", isSolid(evader), false)
	Ragdoll.SetJoints(evader.Model, true)
	HitMotion.settle(evader)
	check("a late limp from the server is undone", isLimp(evader.Model), false)
	now = 0.48
	evader.Status:Step()
	check("solid again after the dash", isSolid(evader), true)

	local rival = bodyAt(stageAt + Vector3.new(1.95, 3, 0))
	check("leaning on a fighter keeps both solid", isSolid(rival) and isSolid(evader), true)
	rival.Root.CFrame = evader.Root.CFrame + Vector3.xAxis
	check("a fighter inside another stops pushing", isSolid(rival), false)
	check("the other one stays solid", isSolid(evader), true)
	rival.Root.CFrame = evader.Root.CFrame + Vector3.xAxis * 1.9
	check("still not solid while they touch", isSolid(rival), false)
	rival.Root.CFrame = evader.Root.CFrame + Vector3.xAxis * 2.1
	check("solid once they are apart", isSolid(rival), true)

	rival.Status:Add("Ragdolled", 1)
	rival.Root.CFrame = CFrame.new(evader.Root.Position - Vector3.yAxis * 2.5) * CFrame.Angles(math.pi / 2, 0, 0)
	now = 1.5
	rival.Status:Step()
	check("getting up under a fighter does not lift them", isSolid(rival), false)
	rival.Root.CFrame = evader.Root.CFrame
	check("nor does standing up inside them", isSolid(rival), false)
	check("and the fighter above stays solid", isSolid(evader), true)
	rival.Root.CFrame = CFrame.new(stageAt + Vector3.new(10, 3, 0))
	check("a dummy is solid again once it stands clear", isSolid(rival), true)

	local function lunge(isSlowed: boolean): number
		local reach = 0
		evader.Status:Add("Dashing", DashConfig.Kinds.Forward.Duration)
		for step = 0, DashConfig.Kinds.Forward.Duration * 60 do
			local gap = 10 - reach
			local speed = DashRules.speedAt("Forward", step / 60)
			reach += (if isSlowed then DashRules.approach(speed, gap) else speed) / 60
			evader.Root.CFrame = rival.Root.CFrame - Vector3.xAxis * (10 - reach)
			check("never solid during a front dash", isSolid(evader), false)
		end
		now += 1
		evader.Status:Step()
		return 10 - reach
	end
	within("a front dash stops in front of its target", lunge(true), 2.2, 3.5)
	check("and is solid at once", isSolid(evader), true)
	check("without touching the target", isSolid(rival), true)
	lunge(false)
	evader.Root.CFrame = rival.Root.CFrame - Vector3.xAxis * 0.5
	check("a front dash that ends inside someone is not pushed out", isSolid(evader), false)
	evader.Root.CFrame = rival.Root.CFrame - Vector3.xAxis * 3
	check("it turns solid after walking clear", isSolid(evader), true)

	rival.Humanoid.Health = 0
	Ragdoll.SetJoints(rival.Model, true)
	HitMotion.settle(rival)
	check("a dead body stays limp", isLimp(rival.Model), true)
	evader.Cleanup:Run()
	rival.Cleanup:Run()
	stage:Destroy()

	return passed, failures
end
