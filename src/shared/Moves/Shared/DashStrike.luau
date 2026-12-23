return {
	Length = 0.653,
	Opens = { Attack = 0.653, Skill = 0.653, Block = 0.653, Jump = 0.653 },
	Endlag = { Hit = 0.1, Blocked = 0.55 },
	Stumble = { Whiff = 0.25, Blocked = 0.55 },
	EndsOnContact = true,
	CanFeint = true,
	Hits = {
		{
			At = 0.325,
			Until = 0.588,
			Box = { Size = Vector3.new(5.35, 4, 7.3), Offset = Vector3.new(0, -0.5, -1) },
			Damage = 2,
			Stun = 0.8,
			Push = { Forward = 5.9, Time = 0.08, Force = 12000 },
			Shake = { Strength = 0.4, Time = 0.14 },
			Reaction = "React2",
			Effect = "DashHit",
			Sound = "HitDash",
			Close = {
				Range = 17.5,
				Stun = 1.42,
				Push = { Forward = 138, Time = 0.65, Force = 100000, Fades = true, TurnsToFace = true },
				Reaction = "Tumble",
			},
		},
	},
}
