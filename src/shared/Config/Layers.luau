--!strict
-- Cake layers from top to bottom. Thickness in voxels, the sum must equal Balance.Plot.SIZE_Y.

export type Layer = { id: string, thickness: number, material: string, color: { number } }

local layers: { Layer } = {
	{ id = "cream", thickness = 8, material = "Snow", color = { 255, 244, 230 } },
	{ id = "dough", thickness = 14, material = "Sandstone", color = { 236, 186, 110 } },
	{ id = "chocolate", thickness = 14, material = "Ground", color = { 104, 62, 38 } },
	{ id = "caramel", thickness = 14, material = "Sand", color = { 224, 142, 46 } },
	{ id = "core", thickness = 14, material = "CrackedLava", color = { 226, 64, 92 } },
}

return layers
