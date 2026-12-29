return {
	Extends = "Basic4",
	Length = 0.75,
	Endlag = { Whiff = 0.65, Hit = 0.5 },
	Animation = "Downslam",
	Settle = 0.2,
	Air = { Lead = 0.05, Fall = 60 },
	Ground = { Effect = "Downslam", Ahead = 4.8 },
	Whoosh = { Sound = "SwingDownslam", Lead = 0.056 },
	Hits = {
		{
			At = 0.25,
			Box = { Size = Vector3.new(6, 9.5, 8.25), Offset = Vector3.new(0, -3.4, -4.1) },
			Push = { Forward = 2, Up = -60, Time = 0.12, Force = 220000, Tip = 9 },
			Shake = { Strength = 0.65, Time = 0.17 },
			Unblockable = true,
			Sound = "HitDownslam",
		},
	},
}
