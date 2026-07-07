local PlacementUtils = {
	Config = {
		Grid_Size = 4,
	},
}

local function ajust(value)
	return math.floor((value / PlacementUtils.Config.Grid_Size) + 0.5) * PlacementUtils.Config.Grid_Size
end

function PlacementUtils:AjustVector(vector: Vector3)
	return Vector3.new(ajust(vector.X), 2, ajust(vector.Z))
end

return PlacementUtils
