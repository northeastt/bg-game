return {
	Extends = "Basic4",
	Length = 0.65,
	Endlag = { Whiff = 0.65, Hit = 0.35, Blocked = 0.55 },
	Animation = "Uptilt",
	Whoosh = { Sound = "SwingUptilt", Lead = 0.056 },
	Hits = {
		{
			At = 0.3,
			Box = { Size = Vector3.new(6, 10, 6.8) },
			Push = { Forward = 0, Up = 55, Time = 0.12, Force = 300000 },
			Shake = { Strength = 0.55, Time = 0.525 },
			Effect = "Uptilt",
			Sound = "HitUptilt",
		},
	},
}
