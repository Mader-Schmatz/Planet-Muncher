--!strict
--!native
-- The only place that writes cake into Roblox terrain. It always draws the level buffer, never the other way round.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local ChunkMask = require(Shared.Core.ChunkMask)
local DigMath = require(Shared.Core.DigMath)
local Layers = require(Shared.Config.Layers)

local VOXEL = Balance.Plot.VOXEL_SIZE
local AIR = Enum.Material.Air

local CakeTerrain = {}

local terrain = Workspace.Terrain
local layerByY: { number } = {}
local materialByY: { Enum.Material } = {}

do
	local top = Balance.Plot.SIZE_Y
	for index, layer in Layers do
		local material = (Enum.Material :: any)[layer.material] :: Enum.Material
		terrain:SetMaterialColor(material, Color3.fromRGB(layer.color[1], layer.color[2], layer.color[3]))
		for y = top - layer.thickness, top - 1 do
			layerByY[y + 1] = index
			materialByY[y + 1] = material
		end
		top -= layer.thickness
	end
	assert(top == 0, "layer thickness does not match the plot height")
end

CakeTerrain.layerByY = layerByY

function CakeTerrain.region(
	origin: Vector3,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number
): Region3
	return Region3.new(origin + Vector3.new(x0, y0, z0) * VOXEL, origin + Vector3.new(x1 + 1, y1 + 1, z1 + 1) * VOXEL)
end

-- Full, untouched cake in all layers.
function CakeTerrain.fill(origin: Vector3, grid: DigMath.Grid)
	local top = grid.sizeY
	for _, layer in Layers do
		local bottom = top - layer.thickness
		terrain:FillRegion(
			CakeTerrain.region(origin, 0, bottom, 0, grid.sizeX - 1, top - 1, grid.sizeZ - 1),
			VOXEL,
			materialByY[top]
		)
		top = bottom
	end
end

type Cube<T> = { { { T } } }

-- WriteVoxels needs tables of exactly the box size. Bites repeat a few sizes, so the tables are reused instead of
-- creating hundreds of them per bite.
local scratch: { [number]: { materials: Cube<Enum.Material>, occupancies: Cube<number> } } = {}
local scratchCount = 0

local function newCube<T>(sizeX: number, sizeY: number, sizeZ: number, value: T): Cube<T>
	local cube = table.create(sizeX)
	for x = 1, sizeX do
		local plane = table.create(sizeY)
		for y = 1, sizeY do
			plane[y] = table.create(sizeZ, value)
		end
		cube[x] = plane
	end
	return cube
end

-- Converts an inclusive voxel box of the level buffer to what WriteVoxels expects. Valid until the next call.
function CakeTerrain.prepare(
	grid: DigMath.Grid,
	levels: buffer,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	fresh: boolean? -- skips the reuse, only to compare both ways
): (Cube<Enum.Material>, Cube<number>)
	local sizeX, sizeY, sizeZ = x1 - x0 + 1, y1 - y0 + 1, z1 - z0 + 1
	local key = sizeX + 1024 * (sizeY + 1024 * sizeZ)
	local cubes = if fresh then nil else scratch[key]
	if not cubes then
		cubes = {
			materials = newCube(sizeX, sizeY, sizeZ, AIR),
			occupancies = newCube(sizeX, sizeY, sizeZ, 0),
		}
		if not fresh then
			if scratchCount >= Balance.Plot.SCRATCH_SIZES then
				table.clear(scratch)
				scratchCount = 0
			end
			scratch[key] = cubes
			scratchCount += 1
		end
	end
	local materials, occupancies = cubes.materials, cubes.occupancies
	for x = x0, x1 do
		local materialPlane, occupancyPlane = materials[x - x0 + 1], occupancies[x - x0 + 1]
		for y = y0, y1 do
			local solid = materialByY[y + 1]
			local materialRow, occupancyRow = materialPlane[y - y0 + 1], occupancyPlane[y - y0 + 1]
			for z = z0, z1 do
				local level = buffer.readu8(levels, DigMath.index(grid, x, y, z))
				materialRow[z - z0 + 1] = if level == 0 then AIR else solid
				occupancyRow[z - z0 + 1] = DigMath.levelToOccupancy(level)
			end
		end
	end
	return materials, occupancies
end

-- Draws an inclusive voxel box of the level buffer.
function CakeTerrain.draw(
	origin: Vector3,
	grid: DigMath.Grid,
	levels: buffer,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number
)
	local materials, occupancies = CakeTerrain.prepare(grid, levels, x0, y0, z0, x1, y1, z1)
	terrain:WriteVoxels(CakeTerrain.region(origin, x0, y0, z0, x1, y1, z1), VOXEL, materials, occupancies)
end

-- Refills the plot and cuts the holes of the given chunks, spread over frames. Yields.
function CakeTerrain.load(origin: Vector3, grid: DigMath.Grid, levels: buffer, chunks: { number })
	CakeTerrain.fill(origin, grid)
	local last = ChunkMask.CHUNK - 1
	local started = os.clock()
	for _, chunk in chunks do
		local x, y, z = ChunkMask.chunkOrigin(grid, chunk)
		CakeTerrain.draw(origin, grid, levels, x, y, z, x + last, y + last, z + last)
		if os.clock() - started > Balance.Plot.LOAD_BUDGET_SECONDS then
			task.wait()
			started = os.clock()
		end
	end
end

return CakeTerrain
