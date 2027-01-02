--!strict
-- Simple tool models made of parts, for a character of size 1. Positions in studs from the hand, -Z points forward.

export type Piece = { shape: string, size: { number }, at: { number }, color: { number } }

local METAL = { 214, 220, 230 }
local WOOD = { 176, 116, 66 }
local RED = { 226, 64, 92 }
local YELLOW = { 255, 190, 60 }
local DARK = { 70, 60, 74 }

local looks: { [string]: { Piece } } = {
	teaspoon = {
		{ shape = "Block", size = { 0.2, 0.2, 2 }, at = { 0, 0, -0.9 }, color = METAL },
		{ shape = "Ball", size = { 0.7, 0.7, 0.7 }, at = { 0, 0, -2.1 }, color = METAL },
	},
	tablespoon = {
		{ shape = "Block", size = { 0.3, 0.25, 2.8 }, at = { 0, 0, -1.2 }, color = METAL },
		{ shape = "Ball", size = { 1.2, 1.2, 1.2 }, at = { 0, 0, -3 }, color = METAL },
	},
	cakeServer = {
		{ shape = "Block", size = { 0.35, 0.35, 1.6 }, at = { 0, 0, -0.6 }, color = RED },
		{ shape = "Block", size = { 1.6, 0.12, 2.4 }, at = { 0, -0.1, -2.6 }, color = METAL },
	},
	shovel = {
		{ shape = "Block", size = { 0.35, 0.35, 4 }, at = { 0, 0, -1.4 }, color = WOOD },
		{ shape = "Block", size = { 2, 0.25, 2.2 }, at = { 0, 0, -4.4 }, color = METAL },
	},
	excavator = {
		{ shape = "Block", size = { 0.6, 0.6, 3.4 }, at = { 0, 0, -1.2 }, color = YELLOW },
		{ shape = "Block", size = { 2.8, 1.6, 2 }, at = { 0, -0.3, -3.8 }, color = YELLOW },
		{ shape = "Block", size = { 2.8, 0.3, 0.8 }, at = { 0, -1, -5.1 }, color = DARK },
	},
}

return looks
