local function sound(id: number, volume: number, pitch: number?)
	return table.freeze({ Id = `rbxassetid://{id}`, Volume = volume, Pitch = pitch or 1 })
end

return table.freeze({
	Default = table.freeze({
		Swing1 = sound(124172692454127, 0.05, 1.4),
		Swing2 = sound(125025362633666, 0.05, 1.4),
		Swing3 = sound(71516569147490, 0.05, 1.4),
		Swing4 = sound(107075981905459, 0.05, 1.4),
		SwingUptilt = sound(107075981905459, 0.05, 1.4),
		SwingDownslam = sound(107075981905459, 0.05, 1.4),

		Hit1 = sound(99938302589677, 0.1),
		Hit2 = sound(130842513924945, 0.1),
		Hit3 = sound(97396610600191, 0.1),
		Hit4 = sound(104596814190575, 0.1),
		HitUptilt = sound(104596814190575, 0.1),
		HitDownslam = sound(120798382071959, 0.35),
		HitDash = sound(119096197527156, 0.55, 0.9),

		BlockStart = sound(94373602198972, 0.1),
		BlockHit1 = sound(78794717315393, 0.05),
		BlockHit2 = sound(98360118266893, 0.05),
		BlockHit3 = sound(119874869654163, 0.05),
		BlockHit4 = sound(132476113716037, 0.05),

		SideDash = sound(82254787229729, 0.35),
		BackDash = sound(113803524800212, 0.35),
		FrontDash = sound(127756481417602, 0.35),
		Evasive = sound(104645358522407, 0.5),
		Fall = sound(126466404384862, 0.05),
	}),

	Ulquiorra = table.freeze({
		Swing1 = sound(138524822106519, 0.11),
		Swing2 = sound(101018448015247, 0.11),
		Swing3 = sound(122987271009779, 0.11),
		Swing4 = sound(109883820308852, 0.07),
		SwingUptilt = sound(83980395857981, 0.35),
		SwingDownslam = sound(84305169219991, 0.41),
		Hit1 = sound(87084615922684, 0.24),
		Hit2 = sound(87084615922684, 0.24),
		Hit3 = sound(87084615922684, 0.24),
		Hit4 = sound(87084615922684, 0.24),
		HitUptilt = sound(101096481953638, 0.35),
		HitDownslam = sound(105480474192832, 0.41),
		HitDash = sound(87084615922684, 1.4, 0.9),
		FrontDash = sound(84074027104729, 0.54),
	}),
})
