--!strict
-- Stomach contents as eaten volume per layer, in 1/256 voxels. No Roblox APIs.

local Stomach = {}

local UNITS = 256

function Stomach.units(contents: { number }): number
	local sum = 0
	for _, units in contents do
		sum += units
	end
	return sum
end

-- Free space in units. 0 while less than minFreeShare is free, so a full stomach does not allow tiny bites.
function Stomach.free(contents: { number }, capacityVoxels: number, minFreeShare: number): number
	local capacity = capacityVoxels * UNITS
	local free = capacity - Stomach.units(contents)
	return if free < capacity * minFreeShare then 0 else free
end

function Stomach.add(contents: { number }, removedByLayer: { [number]: number })
	for layer, units in removedByLayer do
		contents[layer] += units
	end
end

-- Digests up to the given volume, every layer in proportion. Returns the calories gained.
function Stomach.digest(contents: { number }, voxels: number, caloriesByLayer: { number }): number
	local total = Stomach.units(contents)
	if total <= 0 or voxels <= 0 then
		return 0
	end
	local share = math.min(1, voxels * UNITS / total)
	local calories = 0
	for layer, units in contents do
		local digested = units * share
		contents[layer] = if share == 1 then 0 else units - digested
		calories += digested / UNITS * caloriesByLayer[layer]
	end
	return calories
end

return Stomach
