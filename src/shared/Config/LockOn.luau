return table.freeze({
	AcquireDistance = 70,
	AcquireAngle = math.rad(60),
	BreakDistance = 85,
	DistanceWeight = 0.005,
	SwitchMargin = 0.08,

	AimHeight = 1.2,
	PitchLimit = 0.45,
	RestAngle = math.rad(7),
	YawRate = 6,
	YawCap = math.rad(150),
	PitchRate = 2.5,
	PitchCap = math.rad(50),

	MinimumCameraDistance = 2,
	WallPadding = 0.4,

	ManualAimThreshold = 0.2,
	ManualAimTime = 0.25,

	SoftTargeting = true,
	AttackHoming = true,
})
