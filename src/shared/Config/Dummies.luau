return table.freeze({
	RespawnTime = 3,
	SightRange = 30,
	ReachRange = 6.5,
	DashInterval = 1.5,

	List = table.freeze({
		table.freeze({ Name = "Idle Dummy", Brain = "Idle", Kit = "Gabimaru", Position = Vector3.new(-18, 4, -24) }),
		table.freeze({ Name = "Block Dummy", Brain = "Block", Kit = "Levi", Position = Vector3.new(-6, 4, -24) }),
		table.freeze({ Name = "Attack Dummy", Brain = "Attack", Kit = "Gabimaru", Position = Vector3.new(6, 4, -24) }),
		table.freeze({ Name = "Dash Dummy", Brain = "Dash", Kit = "Levi", Position = Vector3.new(18, 4, -24) }),
	}),
})
