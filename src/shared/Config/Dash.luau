local function side()
	return table.freeze({
		Curve = "CubicOut",
		Duration = 0.475,
		StartSpeed = 185,
		EndSpeed = 18.5,
		FacesCamera = true,
	})
end

return table.freeze({
	HorizontalForce = 200000,
	VerticalForce = table.freeze({ Ground = 500, Ledge = 1500 }),
	LedgeProbe = 14,

	FaceCameraTime = 0.5,
	NoParkourTime = 0.45,
	QuietJumpTime = 0.25,
	GamepadSideBias = 1.5,

	Blend = table.freeze({
		DashOverAttack = 0.7,
		AttackOverDash = 0.4,
		SkillOverDash = 0.01,
		StopAfter = 0.55,
		Fade = 0.1,
	}),

	Actions = table.freeze({
		SideDash = table.freeze({
			Duration = 0.475,
			Cooldowns = table.freeze({ SideDashCooldown = 2 }),
		}),
		BackDash = table.freeze({
			Duration = 0.49,
			Cooldowns = table.freeze({ SideDashCooldown = 2 }),
			ImmuneTime = 0.6,
		}),
		FrontDash = table.freeze({
			Duration = 0.653,
			Cooldowns = table.freeze({ FrontDashCooldown = 6 }),
			ImmuneTime = 0.325,
		}),
		Evasive = table.freeze({
			Duration = 0.475,
			Cooldowns = table.freeze({
				SideDashCooldown = 2,
				FrontDashCooldown = 6,
				EvasiveCooldown = 30,
			}),
			ImmuneTime = 0.8,
		}),
	}),

	Kinds = table.freeze({
		Left = side(),
		Right = side(),
		Forward = table.freeze({
			Curve = "Keyed",
			Duration = 0.653,
			Points = table.freeze({
				Vector2.new(0, 165),
				Vector2.new(0.2, 124),
				Vector2.new(0.325, 82),
				Vector2.new(0.653, 20),
			}),
			FacesCamera = false,
		}),
		Back = table.freeze({
			Curve = "Falloff",
			Duration = 0.49,
			StartSpeed = 160,
			EndSpeed = 10,
			KeepPerFrame = 0.91,
			FacesCamera = true,
		}),
	}),
})
