--!strict
-- One cake area per player: level buffer, terrain, floor, walls and platform.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Base64 = require(Shared.Core.Base64)
local ChunkMask = require(Shared.Core.ChunkMask)
local DigMath = require(Shared.Core.DigMath)
local CakeTerrain = require(script.Parent.CakeTerrain)

local Config = Balance.Plot

export type Plot = {
	slot: number,
	origin: Vector3,
	levels: buffer,
	eatenUnits: number,
	busy: boolean, -- terrain is being rebuilt or tested, no digging
	savedHoles: string?, -- set while `levels` holds test data, so a save never stores it
	platform: SpawnLocation,
	owner: Player?,
}

local PlotService = {}

local GRID: DigMath.Grid = {
	sizeX = Config.SIZE_X,
	sizeY = Config.SIZE_Y,
	sizeZ = Config.SIZE_Z,
	voxelSize = Config.VOXEL_SIZE,
}
PlotService.GRID = GRID

local SIZE = Vector3.new(GRID.sizeX, GRID.sizeY, GRID.sizeZ) * GRID.voxelSize

local plots: { Plot } = {}
local byPlayer: { [Player]: Plot } = {}

local function newPart(parent: Instance, className: string, name: string, size: Vector3, position: Vector3): BasePart
	local part = Instance.new(className) :: BasePart
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.TopSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function build(slot: number): Plot
	local origin = Vector3.new((slot - (Config.MAX_PLOTS + 1) / 2) * Config.SPACING, 0, 0)
	origin = Vector3.new(origin.X // GRID.voxelSize * GRID.voxelSize, 0, 0)
	local folder = Instance.new("Folder")
	folder.Name = `Plot{slot}`

	local wall = Config.WALL_THICKNESS
	local depth = Config.PLATFORM_DEPTH
	local centre = origin + SIZE / 2
	local fullHeight = SIZE.Y + Config.WALL_HEIGHT
	local wallY = origin.Y + fullHeight / 2
	local lengthZ = SIZE.Z + depth

	local floor = newPart(
		folder,
		"Part",
		"Floor",
		Vector3.new(SIZE.X, wall, SIZE.Z),
		Vector3.new(centre.X, origin.Y - wall / 2, centre.Z)
	)
	floor.Color = Color3.fromRGB(90, 40, 60)

	-- The platform lies in front of the cake, level with its surface.
	local walls = {
		{ Vector3.new(wall, fullHeight, lengthZ), Vector3.new(origin.X - wall / 2, wallY, centre.Z - depth / 2) },
		{
			Vector3.new(wall, fullHeight, lengthZ),
			Vector3.new(origin.X + SIZE.X + wall / 2, wallY, centre.Z - depth / 2),
		},
		{ Vector3.new(SIZE.X, fullHeight, wall), Vector3.new(centre.X, wallY, origin.Z + SIZE.Z + wall / 2) },
		{ Vector3.new(SIZE.X, fullHeight, wall), Vector3.new(centre.X, wallY, origin.Z - depth - wall / 2) },
		{ Vector3.new(SIZE.X, SIZE.Y, wall), Vector3.new(centre.X, origin.Y + SIZE.Y / 2, origin.Z - wall / 2) },
	}
	for _, data in walls do
		newPart(folder, "Part", "Wall", data[1], data[2]).Transparency = 1
	end

	local platform = newPart(
		folder,
		"SpawnLocation",
		"Platform",
		Vector3.new(SIZE.X, Config.PLATFORM_THICKNESS, depth),
		Vector3.new(centre.X, origin.Y + SIZE.Y - Config.PLATFORM_THICKNESS / 2, origin.Z - depth / 2)
	) :: SpawnLocation
	platform.Color = Color3.fromRGB(255, 170, 200)
	platform.Neutral = true
	platform.Duration = 0
	folder.Parent = Workspace

	return {
		slot = slot,
		origin = origin,
		levels = DigMath.newLevels(GRID),
		eatenUnits = 0,
		busy = false,
		platform = platform,
		owner = nil,
	}
end

function PlotService.assign(player: Player): Plot?
	for slot = 1, Config.MAX_PLOTS do
		local plot = plots[slot]
		if not plot then
			plot = build(slot)
			plots[slot] = plot
		end
		if not plot.owner and not plot.busy then
			plot.owner = player
			byPlayer[player] = plot
			player.RespawnLocation = plot.platform
			return plot
		end
	end
	return nil
end

-- Yields while a test still uses the plot.
function PlotService.release(player: Player)
	local plot = byPlayer[player]
	if plot then
		byPlayer[player] = nil
		while plot.busy do
			task.wait()
		end
		plot.owner = nil
	end
end

function PlotService.get(player: Player): Plot?
	return byPlayer[player]
end

-- Plots without an owner, used by the load test.
function PlotService.freePlots(): { Plot }
	local free = {}
	for slot = 1, Config.MAX_PLOTS do
		local plot = plots[slot]
		if not plot then
			plot = build(slot)
			plots[slot] = plot
		end
		if not plot.owner and not plot.busy then
			table.insert(free, plot)
		end
	end
	return free
end

function PlotService.serialize(plot: Plot): string
	return plot.savedHoles or Base64.encode(ChunkMask.encode(plot.levels, GRID))
end

-- Only the changed chunks can be eaten. Spread over frames, because going through a whole plot stalls the server. Yields.
local function countEaten(levels: buffer, chunks: { number }): number
	local eaten = 0
	local last = ChunkMask.CHUNK - 1
	local started = os.clock()
	for _, chunk in chunks do
		local x0, y0, z0 = ChunkMask.chunkOrigin(GRID, chunk)
		for x = x0, x0 + last do
			for y = y0, y0 + last do
				for z = z0, z0 + last do
					local level = buffer.readu8(levels, DigMath.index(GRID, x, y, z))
					eaten += DigMath.UNITS_PER_VOXEL - DigMath.levelToUnits(level)
				end
			end
		end
		if os.clock() - started > Config.LOAD_BUDGET_SECONDS then
			task.wait()
			started = os.clock()
		end
	end
	return eaten
end

-- Replaces the cake by a saved state, or by a full cake for "". Yields. Returns the number of changed chunks.
function PlotService.restore(plot: Plot, saved: string): number
	local levels: buffer, chunks: { number }
	if saved == "" then
		levels, chunks = DigMath.newLevels(GRID), {}
	else
		levels, chunks = ChunkMask.decode(Base64.decode(saved), GRID)
	end
	plot.levels = levels
	plot.eatenUnits = countEaten(levels, chunks)
	CakeTerrain.load(plot.origin, GRID, levels, chunks)
	return #chunks
end

-- Applies one bite to levels and terrain in one go. Never yields, so bites on the same spot run one after another.
function PlotService.bite(plot: Plot, bite: DigMath.Bite, maxLayer: number): DigMath.Result
	local result = DigMath.apply(plot.levels, GRID, bite, CakeTerrain.layerByY, maxLayer)
	if result.changed then
		plot.eatenUnits += result.removedUnits
		CakeTerrain.draw(
			plot.origin,
			GRID,
			plot.levels,
			result.minX,
			result.minY,
			result.minZ,
			result.maxX,
			result.maxY,
			result.maxZ
		)
	end
	return result
end

function PlotService.eatenShare(plot: Plot): number
	return plot.eatenUnits / (DigMath.voxelCount(GRID) * DigMath.UNITS_PER_VOXEL)
end

function PlotService.goUp(player: Player)
	local plot = byPlayer[player]
	local character = player.Character
	if not plot or not character then
		return
	end
	local _, size = character:GetBoundingBox()
	character:PivotTo(CFrame.new(plot.platform.Position + Vector3.yAxis * (Config.PLATFORM_THICKNESS / 2 + size.Y)))
	local root = character.PrimaryPart
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

return PlotService
