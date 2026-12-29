return table.freeze({
	DefaultKit = "Ulquiorra",

	Timing = table.freeze({
		Tolerance = 0.05,
		ClockLead = 0.1,
		MaxRewind = 0.35,
		MaxWait = 0.15,
		LatenessFade = 0.1,
	}),

	Attack = table.freeze({
		BufferTime = 0.22,
		ComboReset = 1.3,
		DownslamHeight = 4.5,
		MaxBackdate = 0.034,
		MaxTargets = 10,
		WarnRange = 60,
	}),

	Reach = table.freeze({
		BodyPad = Vector3.new(1, 2.5, 1),
		TargetSlack = 3,
		RagdollSlack = 5,
		RagdollSlackPerSecond = 40,
		OriginSlack = 8,
		DashOriginSlack = 26,
	}),

	Block = table.freeze({
		Arc = math.rad(180),
		Cooldown = 0.15,
		RetryTime = 0.1,
	}),

	Ragdoll = table.freeze({
		MaxTime = 4,
	}),

	Getup = table.freeze({
		ImmuneTime = 0.7,
	}),
})
