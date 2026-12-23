return {
	Length = 0.55,
	Opens = { Attack = 0.36, Skill = 0.36, Block = 0.325, BackDash = 0.325, FrontDash = 0.325, Jump = 0.42 },
	Endlag = { Blocked = 0.18 },
	Animation = "Basic1",
	Whoosh = { Sound = "Swing1", Lead = 0.083 },
	Hits = {
		{
			At = 0.233,
			Box = { Size = Vector3.new(6, 6, 6.8), Offset = Vector3.new(0, 0, -2.65) },
			Damage = 2,
			Stun = 0.8,
			Push = { Forward = 5.9, Time = 0.08, Force = 12000 },
			Follow = { Forward = 5.9, Time = 0.08, Force = 12000 },
			Shake = { Strength = 0.34, Time = 0.2 },
			Reaction = "React1",
			Effect = "Hit",
			Sound = "Hit1",
		},
	},
}
