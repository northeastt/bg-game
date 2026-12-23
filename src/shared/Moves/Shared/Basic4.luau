return {
	Extends = "Basic1",
	Length = 0.7,
	Opens = { Attack = 0.6, Skill = 0.6, Block = 0.6, BackDash = 0.4, FrontDash = 0.4, Jump = 0.6 },
	Endlag = { Whiff = 0.7, Hit = 0.25, Blocked = 0.55 },
	Animation = "Basic4",
	Whoosh = { Sound = "Swing4", Lead = 0.056 },
	Hits = {
		{
			At = 0.356,
			Damage = 4,
			Stun = false,
			Ragdoll = 2,
			Push = { Forward = 40, Up = 20, Time = 0.1, Force = 100000 },
			Follow = false,
			Shake = { Strength = 1.2, Time = 0.2 },
			Reaction = "React4",
			Sound = "Hit4",
		},
	},
}
