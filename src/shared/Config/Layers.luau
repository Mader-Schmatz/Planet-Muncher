--!strict
-- Cake layers from top to bottom. Thickness in voxels, calories per voxel, the sum must equal Balance.Plot.SIZE_Y.

export type Layer = { id: string, thickness: number, material: string, color: { number }, calories: number }

local layers: { Layer } = {
	{ id = "cream", thickness = 8, material = "Snow", color = { 255, 244, 230 }, calories = 1 },
	{ id = "dough", thickness = 14, material = "Sandstone", color = { 236, 186, 110 }, calories = 3 },
	{ id = "chocolate", thickness = 14, material = "Ground", color = { 104, 62, 38 }, calories = 8 },
	{ id = "caramel", thickness = 14, material = "Sand", color = { 224, 142, 46 }, calories = 20 },
	{ id = "core", thickness = 14, material = "CrackedLava", color = { 226, 64, 92 }, calories = 50 },
}

return layers
