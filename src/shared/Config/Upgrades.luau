--!strict
-- Upgrades bought with calories. They reset with the planet.

return {
	-- Voxels that fit into the stomach.
	stomach = { levels = 12, start = 150, first = 200, factor = 1.52, price = 80, priceFactor = 2.2 },
	-- Voxels digested per second at the station.
	digestion = { levels = 10, start = 30, first = 51, factor = 1.7, price = 150, priceFactor = 2.5 },
	-- Share of the digestion speed that works everywhere, without the station.
	auto = { levels = 5, start = 0, first = 0.002, factor = 1.6, price = 1500, priceFactor = 4 },
}
