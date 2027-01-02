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

-- Keeps the plane formula stable for axis-aligned planes, where it would divide by zero.
local MIN_NORMAL = 0.01

-- Share of a unit cube behind a plane. `outside` is the signed distance of the cube centre from the plane in cube
-- sizes, positive outside the bite. The normal must have length 1. Exact, replaces sampling for large flat surfaces.
local function planeCoverage(outside: number, normalX: number, normalY: number, normalZ: number): number
	local p = math.max(math.abs(normalX), MIN_NORMAL)
	local q = math.max(math.abs(normalY), MIN_NORMAL)
	local r = math.max(math.abs(normalZ), MIN_NORMAL)
	local t = (p + q + r) / 2 - math.abs(outside)
	if t <= 0 then
		return if outside > 0 then 0 else 1
	end
	-- t is at most half the sum, so the last corner term is never needed.
	local volume = t ^ 3
		- math.max(0, t - p) ^ 3
		- math.max(0, t - q) ^ 3
		- math.max(0, t - r) ^ 3
		+ math.max(0, t - p - q) ^ 3
		+ math.max(0, t - p - r) ^ 3
		+ math.max(0, t - q - r) ^ 3
	local share = volume / (6 * p * q * r)
	return if outside > 0 then share else 1 - share
end

local KIND: { [Shape]: number } = { ball = 1, cylinder = 2, block = 3 }

-- Removes the bite from `levels`. Voxels of a layer above maxLayer are left untouched.
-- layerByY[y + 1] is the layer index of voxel row y. At most maxUnits are removed, starting at the top.
function DigMath.apply(
	levels: buffer,
	grid: Grid,
	bite: Bite,
	layerByY: { number },
	maxLayer: number,
	maxUnits: number?
): Result
	local budget = maxUnits or math.huge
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

	local small = math.min(a, b, c) < SMALL_VOXELS * size
	local samples = if small then SAMPLES_SMALL else SAMPLES_LARGE
	-- A curved surface bends away from its tangent plane, on average by this much within one voxel.
	local bend = if kind == 1 then size / (12 * a) elseif kind == 2 then size / (24 * a) else 0
	local step = size / samples
	local firstSample = (step - size) / 2
	local sampleWeight = 1 / samples ^ 3
	-- Beyond this distance from the voxel centre no sample can touch the surface.
	local cutoff = size * math.sqrt(3) / 2 + step

	local removedUnits = 0
	local removedByLayer: { number } = {}
	local blocked, changed = false, false

	for y = maxY, minY, -1 do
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
				local flat = false
				if centre > -cutoff and not small then
					-- With a single surface close to the voxel its tangent plane is precise enough. Edges are sampled.
					if kind == 1 then
						local length = centre + a
						flat = true
						covered = planeCoverage(centre / size + bend, dx / length, dy / length, dz / length)
					elseif kind == 2 then
						local radial = math.sqrt(right * right + up * up)
						if math.abs(forward) - c <= -cutoff then
							flat = true
							local r, u = right / radial, up / radial
							covered =
								planeCoverage(centre / size + bend, r * rX + u * uX, r * rY + u * uY, r * rZ + u * uZ)
						elseif radial - a <= -cutoff then
							flat = true
							covered = planeCoverage(centre / size, fX, fY, fZ)
						end
					else
						local nearRight = math.abs(right) - a > -cutoff
						local nearUp = math.abs(up) - b > -cutoff
						local nearForward = math.abs(forward) - c > -cutoff
						if nearRight and not nearUp and not nearForward then
							flat = true
							covered = planeCoverage(centre / size, rX, rY, rZ)
						elseif nearUp and not nearRight and not nearForward then
							flat = true
							covered = planeCoverage(centre / size, uX, uY, uZ)
						elseif nearForward and not nearRight and not nearUp then
							flat = true
							covered = planeCoverage(centre / size, fX, fY, fZ)
						end
					end
				end
				if centre > -cutoff and not flat then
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
					elseif budget >= 1 then
						if units - remaining > budget then
							remaining = math.max(2, math.ceil(units - budget))
						end
						budget -= units - remaining
						buffer.writeu8(levels, index, if remaining == 0 then 0 else remaining - 1)
						removedInRow += units - remaining
						changed = changed or remaining < units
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
