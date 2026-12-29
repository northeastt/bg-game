local Priority = Enum.AnimationPriority

return table.freeze({
	Swing = table.freeze({
		Priority = Priority.Action2,
		Fade = 0.05,
		MinFade = 0.01,
		StopFade = 0.1,
		DashTail = 0.18,
		DashFade = 0.12,
	}),
	Block = table.freeze({ Priority = Priority.Action2, Fade = 0.05, StopFade = 0.08 }),
	BlockReact = table.freeze({ Priority = Priority.Action3, Fade = 0.05 }),
	React = table.freeze({ Priority = Priority.Action4, Fade = 0.05, StopFade = 0.1, HandoffFade = 0.06 }),
	Getup = table.freeze({ Priority = Priority.Action, Fade = 0.05 }),
	Dash = table.freeze({
		Priority = Priority.Action,
		Fade = 0.1,
		SideFade = 0.067,
		SideHold = 0.333,
		SideSpeed = 1.044,
		LeastFade = 0.05,
	}),
	Lunge = table.freeze({
		Priority = Priority.Action3,
		LoopPriority = Priority.Action2,
		StrikePriority = Priority.Action4,
		Fade = 0.05,
		LoopFade = 0.2,
		StopFade = 0.1,
		StrikeFade = 0.033,
		StrikeLead = 0.067,
		StrikeContact = 0.083,
		SettleAt = 0.3,
		SettleFade = 0.25,
	}),

	Launch = table.freeze({
		SettleFrom = 0.4,
		SettleSpeed = 5,
		SettleSpin = 1.5,
		SettleBy = 1.4,
		StartDistance = 2,
		FollowRate = 10,
		FollowGive = 0.7,
		BlendTime = 0.4,
		RejectTime = 0.2,
		GiveUp = 0.9,
		StandRate = 26,
		StandTime = 0.35,
		StandFade = 0.15,
		StandGap = 3,
	}),

	Camera = table.freeze({ FieldOfView = 70, StartDistance = 18, StartTime = 1 }),
	ShakeAmount = 0,

	FaceAttackerTime = 0.15,

	BlockShake = table.freeze({ Strength = 0.45, Time = 0.14 }),
	BlockedShake = table.freeze({ Strength = 0.3, Time = 0.14 }),
	EvasiveShake = table.freeze({ Strength = 0.5, Time = 0.18 }),

	SoundDistance = NumberRange.new(10, 120),
	EffectDistance = 250,
})
