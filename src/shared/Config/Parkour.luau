return table.freeze({
	Vault = table.freeze({
		ProbeRadius = 0.45,
		ProbeDistance = 4,
		WallSteepness = 0.2,
		TopProbeHeight = 4,
		TopProbeInset = 0.5,
		TopProbeDepth = 5,
		BodyProbeHeight = 0.5,
		BodyProbeDistance = 4.5,

		LowRise = 1.5,
		LowDistance = 2.5,
		Force = 75000,

		CooldownTime = 0.45,
		NoJumpTime = 0.55,
		NoParkourTime = 0.4,

		Low = table.freeze({
			Clip = "VaultLow",
			ClearHeight = 4,
			ClearDistance = 6,
			Phases = table.freeze({
				table.freeze({ Forward = 17, Up = 15, Time = 0.155 }),
				table.freeze({ Forward = 25, Up = 5, Time = 0.155 }),
			}),
		}),
		Medium = table.freeze({
			Clip = "VaultMedium",
			ClearHeight = 6.5,
			ClearDistance = 4.25,
			Phases = table.freeze({
				table.freeze({ Forward = 16, Up = 18, Time = 0.32 }),
			}),
		}),
	}),

	WallJump = table.freeze({
		ProbeHeight = 1.5,
		ProbeDistance = 5.25,
		MaxPerAirtime = 3,
		MaxWhenHurt = 1,
		HurtHealth = 1 / 2.65,

		Cling = table.freeze({ Toward = 30, Up = 10, Time = 0.175, Force = 3500 }),
		Leap = table.freeze({
			Away = 40,
			Forward = 35,
			Up = 25,
			UpAgainstWall = 39,
			AheadProbe = 3.5,
			Time = 0.3,
			EndScale = 0.825,
			Force = 90000,
		}),
		HurtUpScale = 0.9,

		CooldownTime = 0.5,
		VaultCooldownTime = 1.475,
		NoJumpTime = 0.65,
	}),
})
