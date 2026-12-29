local MapCast = { PassingGroup = "Passing" }

function MapCast.params(model: Model): RaycastParams
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.CollisionGroup = MapCast.PassingGroup

	local map = workspace:FindFirstChild("Map")
	if map then
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map, workspace.Terrain }
	else
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model }
	end
	return params
end

return MapCast
