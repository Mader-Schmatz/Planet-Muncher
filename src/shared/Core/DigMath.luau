--!strict
--!native
--!optimize 2
-- Pure bite maths on a voxel fill-level buffer. No Roblox APIs.
--
-- Levels mirror the 8-bit occupancy of the engine: level 0 is air, level n > 0 means (n + 1) / 256 full.
-- Volume is counted in whole units of 1/256 voxel, so nothing is lost or created by rounding.

local DigMath = {}

export type Shape = "ball" | "cylinder" | "block"

export type Grid = {
	sizeX: number,
	sizeY: number,
	sizeZ: number,
	voxelSize: number,
}

-- Half extents run along right, up and forward. Forward is the dig direction and the axis of a cylinder.
export type Bite = {
	shape: Shape,
	x: number,
	y: number,
	z: number,
	halfRight: number,
	halfUp: number,
	halfForward: number,
	rightX: number,
	rightY: number,
	rightZ: number,
	upX: number,
	upY: number,
	upZ: number,
	forwardX: number,
	forwardY: number,
	forwardZ: number,
}

export type Result = {
	removedUnits: number,
	removedByLayer: { number },
	blocked: boolean, -- a harder layer was inside the bite and stayed
	changed: boolean,
	minX: number,
	minY: number,
	minZ: number,
	maxX: number,
	maxY: number,
	maxZ: number,
}

DigMath.UNITS_PER_VOXEL = 256
DigMath.FULL_LEVEL = 255

local UNITS = 256
-- Samples per axis in voxels cut by the surface. Small bites need more, large ones have more such voxels.
local SAMPLES_SMALL = 8
local SAMPLES_LARGE = 4
-- A voxel that was already bitten and drops below this many units is eaten completely.
local CRUMB_UNITS = 26
local SMALL_VOXELS = 1.5 -- a bite counts as small if its thinnest half extent is below this many voxels

function DigMath.index(grid: Grid, x: number, y: number, z: number): number
	return x + grid.sizeX * (z + grid.sizeZ * y)
end

function DigMath.voxelCount(grid: Grid): number
	return grid.sizeX * grid.sizeY * grid.sizeZ
end

function DigMath.levelToUnits(level: number): number
	return if level == 0 then 0 else level + 1
end

function DigMath.levelToOccupancy(level: number): number
	return if level == 0 then 0 else (level + 1) / UNITS
end

function DigMath.newLevels(grid: Grid): buffer
	local levels = buffer.create(DigMath.voxelCount(grid))
	buffer.fill(levels, 0, DigMath.FULL_LEVEL)
	return levels
end

function DigMath.shapeVolume(shape: Shape, halfRight: number, halfUp: number, halfForward: number): number
	if shape == "ball" then
		return 4 / 3 * math.pi * halfRight ^ 3
	elseif shape == "cylinder" then
		return math.pi * halfRight ^ 2 * halfForward * 2
	end
	return 8 * halfRight * halfUp * halfForward
end

-- direction must be a unit vector.
function DigMath.newBite(
	shape: Shape,
	halfRight: number,
	halfUp: number,
	halfForward: number,
	x: number,
	y: number,
	z: number,
	directionX: number,
	directionY: number,
	directionZ: number
): Bite
	-- right = worldUp x forward, falling back to the X axis when digging straight up or down
	local rightX, rightZ = directionZ, -directionX
	local length = math.sqrt(rightX * rightX + rightZ * rightZ)
	if length < 1e-4 then
		rightX, rightZ = 1, 0
	else
		rightX, rightZ = rightX / length, rightZ / length
	end
	return {
		shape = shape,
		x = x,
		y = y,
		z = z,
		halfRight = halfRight,
		halfUp = halfUp,
		halfForward = halfForward,
		rightX = rightX,
		rightY = 0,
		rightZ = rightZ,
		upX = directionY * rightZ,
		upY = directionZ * rightX - directionX * rightZ,
		upZ = -directionY * rightX,
		forwardX = directionX,
		forwardY = directionY,
		forwardZ = directionZ,
	}
end

-- Signed distance to the surface (negative inside), never larger in magnitude than the true distance.
local function distance(
	kind: number,
	a: number,
	b: number,
	c: number,
	right: number,
	up: number,
	forward: number
): number
	if kind == 1 then
		return math.sqrt(right * right + up * up + forward * forward) - a
	elseif kind == 2 then
		return math.max(math.sqrt(right * right + up * up) - a, math.abs(forward) - c)
	end
	return math.max(math.abs(right) - a, math.abs(up) - b, math.abs(forward) - c)
end

local KIND: { [Shape]: number } = { ball = 1, cylinder = 2, block = 3 }

-- Removes the bite from `levels`. Voxels of a layer above maxLayer are left untouched.
-- layerByY[y + 1] is the layer index of voxel row y.
function DigMath.apply(levels: buffer, grid: Grid, bite: Bite, layerByY: { number }, maxLayer: number): Result
	local size = grid.voxelSize
	local kind = KIND[bite.shape]
	local a, b, c = bite.halfRight, bite.halfUp, bite.halfForward
	local rX, rY, rZ = bite.rightX, bite.rightY, bite.rightZ
	local uX, uY, uZ = bite.upX, bite.upY, bite.upZ
	local fX, fY, fZ = bite.forwardX, bite.forwardY, bite.forwardZ

	local extentX, extentY, extentZ = a, a, a
	if kind ~= 1 then
		extentX = math.abs(rX) * a + math.abs(uX) * b + math.abs(fX) * c
		extentY = math.abs(rY) * a + math.abs(uY) * b + math.abs(fY) * c
		extentZ = math.abs(rZ) * a + math.abs(uZ) * b + math.abs(fZ) * c
	end
	local minX = math.max(0, (bite.x - extentX) // size)
	local minY = math.max(0, (bite.y - extentY) // size)
	local minZ = math.max(0, (bite.z - extentZ) // size)
	local maxX = math.min(grid.sizeX - 1, (bite.x + extentX) // size)
	local maxY = math.min(grid.sizeY - 1, (bite.y + extentY) // size)
	local maxZ = math.min(grid.sizeZ - 1, (bite.z + extentZ) // size)

	local samples = if math.min(a, b, c) < SMALL_VOXELS * size then SAMPLES_SMALL else SAMPLES_LARGE
	local step = size / samples
	local firstSample = (step - size) / 2
	local sampleWeight = 1 / samples ^ 3
	-- Beyond this distance from the voxel centre no sample can touch the surface.
	local cutoff = size * math.sqrt(3) / 2 + step

	local removedUnits = 0
	local removedByLayer: { number } = {}
	local blocked, changed = false, false

	for y = minY, maxY do
		local layer = layerByY[y + 1]
		local removedInRow = 0
		local tooHard = layer > maxLayer
		local dy = (y + 0.5) * size - bite.y
		for z = minZ, maxZ do
			local dz = (z + 0.5) * size - bite.z
			local rowIndex = grid.sizeX * (z + grid.sizeZ * y)
			for x = minX, maxX do
				local index = rowIndex + x
				local level = buffer.readu8(levels, index)
				if level == 0 then
					continue
				end
				local dx = (x + 0.5) * size - bite.x
				local right = dx * rX + dy * rY + dz * rZ
				local up = dx * uX + dy * uY + dz * uZ
				local forward = dx * fX + dy * fY + dz * fZ
				local centre = distance(kind, a, b, c, right, up, forward)
				if centre >= cutoff then
					continue
				end

				local covered = 1
				if centre > -cutoff then
					covered = 0
					for i = 0, samples - 1 do
						local sx = firstSample + i * step
						for j = 0, samples - 1 do
							local sy = firstSample + j * step
							for k = 0, samples - 1 do
								local sz = firstSample + k * step
								local d = distance(
									kind,
									a,
									b,
									c,
									right + sx * rX + sy * rY + sz * rZ,
									up + sx * uX + sy * uY + sz * uZ,
									forward + sx * fX + sy * fY + sz * fZ
								)
								-- Samples near the surface count partially, which keeps small bites accurate.
								covered += math.clamp(0.5 - d / step, 0, 1)
							end
						end
					end
					covered *= sampleWeight
				end

				local units = level + 1
				-- A bite takes its share of what is left. Otherwise a second bite on the same spot would remove
				-- nothing, while the engine still draws the thin rest as solid ground.
				local remaining = math.floor((1 - covered) * units + 0.5)
				if remaining < 2 or (covered > 0 and units < UNITS and remaining < CRUMB_UNITS) then
					remaining = 0 -- 1/256 has no level of its own
				end
				if remaining < units then
					if tooHard then
						blocked = true
					else
						buffer.writeu8(levels, index, if remaining == 0 then 0 else remaining - 1)
						removedInRow += units - remaining
						changed = true
					end
				end
			end
		end
		if removedInRow > 0 then
			removedByLayer[layer] = (removedByLayer[layer] or 0) + removedInRow
			removedUnits += removedInRow
		end
	end

	return {
		removedUnits = removedUnits,
		removedByLayer = removedByLayer,
		blocked = blocked,
		changed = changed,
		minX = minX,
		minY = minY,
		minZ = minZ,
		maxX = maxX,
		maxY = maxY,
		maxZ = maxZ,
	}
end

return DigMath
