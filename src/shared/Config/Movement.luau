return table.freeze({
	WalkSpeed = 14,
	SprintBonus = 9.25,
	SprintForwardInput = 0.15,
	SprintMinimumSpeed = 2,

	BackpedalPenalty = 1.5,
	BackpedalFacing = -0.667,

	HeldSpeeds = table.freeze({
		Ragdolled = 0,
		Endlag = 0,
		Stunned = 0.32,
		Stumble = 1.4,
		Blocking = 4,
	}),

	WalkClipSpeed = 13.5,
	RunClipSpeed = 23,
	ClipSpeedRange = NumberRange.new(0.1, 2),
	StateFade = 0.2,

	LeanPerSpeed = 0.005,
	LeanLimit = 0.2,
	LeanRate = 15,

	Jump = table.freeze({
		Height = 7.2,
		FatigueWindow = 0.75,
		FatigueStep = 0.72,
		MinimumHeight = 2.5,
		LockTime = 2,
		RunClipSpeed = 0.1,
		MarkTime = 0.3,
		CapTime = 0.12,
		CapMargin = 1.2,
	}),

	Landing = table.freeze({
		HeavyFallSpeed = -100,
		HardFallSpeed = -65,
		Heavy = table.freeze({ Clip = "LandHeavy", Fade = 0.075, Weight = 1, Speed = 1 }),
		Hard = table.freeze({ Clip = "Land", Fade = 0.1, Weight = 0.85, Speed = 1.485 }),
		Soft = table.freeze({ Clip = "Land", Fade = 0.1, Weight = 0.5, Speed = 1.485 }),
	}),
})
