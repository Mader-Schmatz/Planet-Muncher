--!strict
-- One cake area per player: level buffer, terrain, floor, walls and platform.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Base64 = require(Shared.Core.Base64)
local ChunkMask = require(Shared.Core.ChunkMask)
local DigMath = require(Shared.Core.DigMath)
local Layers = require(Shared.Config.Layers)
local Net = require(Shared.Net)
local CakeTerrain = require(script.Parent.CakeTerrain)

local Config = Balance.Plot

export type Plot = {
	slot: number,
	origin: Vector3,
	levels: buffer,
	eatenUnits: number,
	eatenByLayer: { number },
	busy: boolean, -- terrain is being rebuilt or tested, no digging
	savedHoles: string?, -- set while `levels` holds test data, so a save never stores it
	platform: SpawnLocation,
	station: BasePart,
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

-- A plate with a glowing rim. Standing on it digests the stomach contents.
local function buildStation(parent: Instance, top: Vector3): BasePart
	local diameter = Balance.Stomach.STATION_RADIUS * 2
	local function disc(name: string, height: number, width: number, color: Color3, material: Enum.Material): BasePart
		local part = newPart(parent, "Part", name, Vector3.new(height, width, width), top + Vector3.yAxis * height / 2);
		(part :: Part).Shape = Enum.PartType.Cylinder
		part.Orientation = Vector3.new(0, 0, 90)
		part.Color = color
		part.Material = material
		return part
	end
	disc("StationRim", 0.4, diameter, Color3.fromRGB(255, 214, 92), Enum.Material.Neon)
	local plate = disc("Station", 0.6, diameter - 4, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
	plate:AddTag("Station") -- clients add the localized sign
	return plate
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
	local station =
		buildStation(folder, Vector3.new(centre.X, origin.Y + SIZE.Y, origin.Z - Balance.Stomach.STATION_DISTANCE))
	folder.Parent = Workspace

	return {
		slot = slot,
		origin = origin,
		levels = DigMath.newLevels(GRID),
		eatenUnits = 0,
		eatenByLayer = table.create(#Layers, 0),
		busy = false,
		platform = platform,
		station = station,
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
local function countEaten(levels: buffer, chunks: { number }): (number, { number })
	local eaten = 0
	local byLayer = table.create(#Layers, 0)
	local last = ChunkMask.CHUNK - 1
	local started = os.clock()
	for _, chunk in chunks do
		local x0, y0, z0 = ChunkMask.chunkOrigin(GRID, chunk)
		for y = y0, y0 + last do
			local row = 0
			for z = z0, z0 + last do
				for x = x0, x0 + last do
					local level = buffer.readu8(levels, DigMath.index(GRID, x, y, z))
					row += DigMath.UNITS_PER_VOXEL - DigMath.levelToUnits(level)
				end
			end
			byLayer[CakeTerrain.layerByY[y + 1]] += row
			eaten += row
		end
		if os.clock() - started > Config.LOAD_BUDGET_SECONDS then
			task.wait()
			started = os.clock()
		end
	end
	return eaten, byLayer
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
	plot.eatenUnits, plot.eatenByLayer = countEaten(levels, chunks)
	CakeTerrain.load(plot.origin, GRID, levels, chunks)
	return #chunks
end

-- Applies one bite to levels and terrain in one go. Never yields, so bites on the same spot run one after another.
function PlotService.bite(plot: Plot, bite: DigMath.Bite, maxLayer: number, maxUnits: number?): DigMath.Result
	local result = DigMath.apply(plot.levels, GRID, bite, CakeTerrain.layerByY, maxLayer, maxUnits)
	if result.changed then
		plot.eatenUnits += result.removedUnits
		for layer, units in result.removedByLayer do
			plot.eatenByLayer[layer] += units
		end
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

-- Cake left per layer in 1/256 voxels.
function PlotService.remainingUnits(plot: Plot): { number }
	local remaining = {}
	for layer, eaten in plot.eatenByLayer do
		remaining[layer] = Layers[layer].thickness * GRID.sizeX * GRID.sizeZ * DigMath.UNITS_PER_VOXEL - eaten
	end
	return remaining
end

function PlotService.isAtStation(plot: Plot, position: Vector3, scale: number): boolean
	local station = plot.station.Position
	local radius = Balance.Stomach.STATION_RADIUS + Balance.Stomach.STATION_RADIUS_PER_SCALE * scale
	local offset = (position - station) * Vector3.new(1, 0, 1)
	return offset.Magnitude <= radius and position.Y > station.Y and position.Z < plot.origin.Z
end

-- Puts the player on the station, looking at the cake.
function PlotService.goUp(player: Player)
	local plot = byPlayer[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not plot or not character or not humanoid or not root then
		return
	end
	local standing = humanoid.HipHeight + root.Size.Y / 2
	local station = plot.station
	local position = station.Position + Vector3.yAxis * (station.Size.X / 2 + standing)
	character:PivotTo(CFrame.lookAlong(position, Vector3.zAxis))
	root.AssemblyLinearVelocity = Vector3.zero
	Net.get("Report"):FireClient(player, "placed", {}) -- the client turns its camera to the cake
end

return PlotService
