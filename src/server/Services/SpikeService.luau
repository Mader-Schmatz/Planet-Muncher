--!strict
--!native
-- Measurements and shortcuts for developers. Players cannot reach them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Base64 = require(Shared.Core.Base64)
local ChunkMask = require(Shared.Core.ChunkMask)
local DigMath = require(Shared.Core.DigMath)
local Economy = require(Shared.Core.Economy)
local Layers = require(Shared.Config.Layers)
local Net = require(Shared.Net)
local Tools = require(Shared.Config.Tools)
local CakeTerrain = require(script.Parent.CakeTerrain)
local DataService = require(script.Parent.DataService)
local DigService = require(script.Parent.DigService)
local PlotService = require(script.Parent.PlotService)
local StomachService = require(script.Parent.StomachService)

local Config = Balance.Spike
local GRID = PlotService.GRID
local VOXEL = Balance.Plot.VOXEL_SIZE
local ALL_LAYERS = #Layers

local SpikeService = {}

local terrain = Workspace.Terrain
local running = false

-- The test area lies far below the row of plots in Z, away from every player.
local SCRATCH_ORIGIN = Vector3.new(0, 0, 4096)
local SCRATCH: DigMath.Grid = {
	sizeX = Config.SCRATCH_SIZE,
	sizeY = Config.SCRATCH_SIZE,
	sizeZ = Config.SCRATCH_SIZE,
	voxelSize = VOXEL,
}

local function report(player: Player, key: string, ...: any)
	print(`[spike] {key}`, ...)
	Net.get("Report"):FireClient(player, key, { ... })
end

local function scratchRegion(): Region3
	local last = Config.SCRATCH_SIZE - 1
	return CakeTerrain.region(SCRATCH_ORIGIN, 0, 0, 0, last, last, last)
end

local function scratchVolume(): number
	local _, occupancies = terrain:ReadVoxels(scratchRegion(), VOXEL)
	local sum = 0
	-- ipairs skips the extra Size field of the result.
	for _, plane in ipairs(occupancies :: any) do
		for _, row in plane do
			for _, occupancy in row do
				sum += occupancy
			end
		end
	end
	return sum
end

local function engineFill(tool: Tools.Tool, position: Vector3, direction: Vector3)
	local world = SCRATCH_ORIGIN + position
	local up = if math.abs(direction.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local frame = CFrame.lookAt(world, world + direction, up)
	local half = tool.half
	if tool.shape == "ball" then
		terrain:FillBall(world, half[1], Enum.Material.Air)
	elseif tool.shape == "cylinder" then
		-- FillCylinder runs along its Y axis
		terrain:FillCylinder(frame * CFrame.Angles(math.pi / 2, 0, 0), half[3] * 2, half[1], Enum.Material.Air)
	else
		terrain:FillBlock(frame, Vector3.new(half[1], half[2], half[3]) * 2, Enum.Material.Air)
	end
end

local tests: { [string]: (Player, PlotService.Plot) -> () } = {}

-- Volume that really disappears from the terrain, for our own maths and for the engine's Fill functions.
function tests.volume(player, _plot)
	local directions = { Vector3.new(0, -1, 0), Vector3.new(1, 0, 0), Vector3.new(0.3, -0.8, 0.5).Unit }
	local offsets = { Vector3.zero, Vector3.new(0.7, 1.9, 3.1) }
	local middle = Vector3.one * Config.SCRATCH_SIZE * VOXEL / 2
	local layerByY = table.create(SCRATCH.sizeY, 1)
	local last = Config.SCRATCH_SIZE - 1

	for _, tool in Tools do
		local expected = DigMath.shapeVolume(tool.shape, tool.half[1], tool.half[2], tool.half[3]) / VOXEL ^ 3
		local worstOwn, worstEngine = 0, 0
		for _, direction in directions do
			for _, offset in offsets do
				terrain:FillRegion(scratchRegion(), VOXEL, Enum.Material.Snow)
				local full = scratchVolume()
				engineFill(tool, middle + offset, direction)
				worstEngine = math.max(worstEngine, math.abs((full - scratchVolume()) / expected - 1))

				local levels = DigMath.newLevels(SCRATCH)
				DigMath.apply(levels, SCRATCH, DigService.newBite(tool, middle + offset, direction), layerByY, 1)
				CakeTerrain.draw(SCRATCH_ORIGIN, SCRATCH, levels, 0, 0, 0, last, last, last)
				worstOwn = math.max(worstOwn, math.abs((full - scratchVolume()) / expected - 1))
				task.wait()
			end
		end
		report(player, "result.volume", "tool." .. tool.id, worstOwn * 100, worstEngine * 100)
	end
	terrain:FillRegion(scratchRegion(), VOXEL, Enum.Material.Air)
end

local function randomBite(random: Random, tool: Tools.Tool): DigMath.Bite
	local size = Vector3.new(GRID.sizeX, GRID.sizeY, GRID.sizeZ) * VOXEL
	local position = Vector3.new(random:NextNumber(), random:NextNumber(), random:NextNumber()) * size
	return DigService.newBite(tool, position, random:NextUnitVector())
end

local function clearPlot(plot: PlotService.Plot)
	terrain:FillRegion(
		CakeTerrain.region(plot.origin, 0, 0, 0, GRID.sizeX - 1, GRID.sizeY - 1, GRID.sizeZ - 1),
		VOXEL,
		Enum.Material.Air
	)
	plot.busy = false
end

-- Server time of the largest bites, maths and terrain together.
function tests.biteTime(player, _plot)
	local plot = PlotService.freePlots()[1]
	assert(plot, "no free plot")
	plot.busy = true
	PlotService.restore(plot, "")
	local random = Random.new(1)
	for _, id in { "excavator", "donutDrill" } do
		local index = 1
		while Tools[index].id ~= id do
			index += 1
		end
		local sum, longest = 0, 0
		for _ = 1, Config.TIMED_BITES do
			local bite = randomBite(random, Tools[index])
			local started = os.clock()
			PlotService.bite(plot, bite, ALL_LAYERS)
			local elapsed = os.clock() - started
			sum += elapsed
			longest = math.max(longest, elapsed)
			task.wait()
		end
		report(player, "result.biteTime", "tool." .. id, sum / Config.TIMED_BITES * 1000, longest * 1000)
	end
	clearPlot(plot)
end

-- Simulated players dig with the largest tool in all free plots while the real player keeps digging.
function tests.sixPlayers(player, _plot)
	local plots = PlotService.freePlots()
	for _, plot in plots do
		plot.busy = true
		PlotService.restore(plot, "")
	end
	local excavator = Tools[1]
	for _, tool in Tools do
		if tool.id == "excavator" then
			excavator = tool
		end
	end

	task.wait(Config.SETTLE_SECONDS)
	local random = Random.new(2)
	local nextBite: { number } = {}
	for index in plots do
		nextBite[index] = os.clock() + random:NextNumber() * Config.BOT_BITE_SECONDS
	end
	local frames, bites, longestFrame, longestBite = 0, 0, 0, 0
	local started = os.clock()
	while os.clock() - started < Config.SIX_PLAYER_SECONDS do
		for index, plot in plots do
			if os.clock() >= nextBite[index] then
				nextBite[index] += Config.BOT_BITE_SECONDS
				local before = os.clock()
				PlotService.bite(plot, randomBite(random, excavator), ALL_LAYERS)
				longestBite = math.max(longestBite, os.clock() - before)
				bites += 1
			end
		end
		longestFrame = math.max(longestFrame, RunService.Heartbeat:Wait())
		frames += 1
	end
	report(player, "result.sixPlayers", frames / (os.clock() - started), longestFrame * 1000, bites, longestBite * 1000)
	for _, plot in plots do
		clearPlot(plot)
		task.wait()
	end
end

-- Splits the time of excavator bites into maths, tables and WriteVoxels, and prints the slowest bites.
-- Runs the same load twice: with new tables for every bite (as in phase 0) and with reused ones.
function tests.biteParts(player, _plot)
	local plots = PlotService.freePlots()
	local excavator = Tools[5]
	assert(excavator.id == "excavator", "wrong tool")
	for _, fresh in { true, false } do
		for _, plot in plots do
			plot.busy = true
			PlotService.restore(plot, "")
		end
		task.wait(Config.SETTLE_SECONDS)
		local random = Random.new(2)
		local rows: { { number } } = {}
		local nextBite = os.clock()
		local started = nextBite
		local turn = 0
		while os.clock() - started < Config.SIX_PLAYER_SECONDS do
			while os.clock() >= nextBite do
				nextBite += Config.BOT_BITE_SECONDS / #plots
				turn = turn % #plots + 1
				local plot = plots[turn]
				local bite = randomBite(random, excavator)
				local heap = gcinfo()
				local t0 = os.clock()
				local r = DigMath.apply(plot.levels, GRID, bite, CakeTerrain.layerByY, ALL_LAYERS)
				local t1 = os.clock()
				if r.changed then
					local materials, occupancies =
						CakeTerrain.prepare(GRID, plot.levels, r.minX, r.minY, r.minZ, r.maxX, r.maxY, r.maxZ, fresh)
					local t2 = os.clock()
					terrain:WriteVoxels(
						CakeTerrain.region(plot.origin, r.minX, r.minY, r.minZ, r.maxX, r.maxY, r.maxZ),
						VOXEL,
						materials,
						occupancies
					)
					local t3 = os.clock()
					table.insert(rows, { t3 - t0, t1 - t0, t2 - t1, t3 - t2, gcinfo() - heap, t0 - started })
				end
			end
			RunService.Heartbeat:Wait()
		end
		for column, name in { "total", "maths", "tables", "write" } do
			table.sort(rows, function(a, b)
				return a[column] < b[column]
			end)
			local sum = 0
			for _, row in rows do
				sum += row[column]
			end
			local function at(share: number): number
				return rows[math.max(1, math.ceil(#rows * share))][column] * 1000
			end
			print(
				string.format(
					"[biteParts] fresh=%s %s n=%d mean=%.2f p50=%.2f p95=%.2f p99=%.2f max=%.2f ms",
					tostring(fresh),
					name,
					#rows,
					sum / #rows * 1000,
					at(0.5),
					at(0.95),
					at(0.99),
					at(1)
				)
			)
		end
		table.sort(rows, function(a, b)
			return a[1] > b[1]
		end)
		for index = 1, math.min(8, #rows) do
			local row = rows[index]
			print(
				string.format(
					"[biteParts] slow %d at %.1fs total=%.2f maths=%.2f tables=%.2f write=%.2f ms heap=%+d KB",
					index,
					row[6],
					row[1] * 1000,
					row[2] * 1000,
					row[3] * 1000,
					row[4] * 1000,
					row[5]
				)
			)
		end
		for _, plot in plots do
			clearPlot(plot)
			task.wait()
		end
	end
	report(player, "result.biteParts")
end

-- Occupancy as the engine reports it, negative for a material that does not belong to the layer.
local function snapshot(plot: PlotService.Plot): buffer
	local values = buffer.create(DigMath.voxelCount(GRID) * 4)
	local slab = ChunkMask.CHUNK
	for x0 = 0, GRID.sizeX - 1, slab do
		local materials, occupancies = terrain:ReadVoxels(
			CakeTerrain.region(plot.origin, x0, 0, 0, x0 + slab - 1, GRID.sizeY - 1, GRID.sizeZ - 1),
			VOXEL
		)
		for x = 1, slab do
			for y = 1, GRID.sizeY do
				local materialRow = (materials :: any)[x][y]
				local occupancyRow = (occupancies :: any)[x][y]
				for z = 1, GRID.sizeZ do
					local value = occupancyRow[z] + materialRow[z].Value
					buffer.writef32(values, DigMath.index(GRID, x0 + x - 1, y - 1, z - 1) * 4, value)
				end
			end
		end
		task.wait()
	end
	return values
end

-- The rejoin test: save, wipe, load from the saved text and compare the real terrain voxel by voxel.
function tests.reload(player, plot)
	plot.busy = true
	local before = snapshot(plot)
	local saved = PlotService.serialize(plot)
	plot.savedHoles = saved
	terrain:FillRegion(
		CakeTerrain.region(plot.origin, 0, 0, 0, GRID.sizeX - 1, GRID.sizeY - 1, GRID.sizeZ - 1),
		VOXEL,
		Enum.Material.Air
	)
	task.wait(1)
	local started = os.clock()
	PlotService.restore(plot, saved)
	local seconds = os.clock() - started
	plot.savedHoles = nil

	local after = snapshot(plot)
	local different, largest = 0, 0
	for index = 0, buffer.len(before) - 4, 4 do
		local delta = math.abs(buffer.readf32(before, index) - buffer.readf32(after, index))
		if delta > 0 then
			different += 1
			largest = math.max(largest, delta)
		end
	end
	report(player, "result.reload", different, DigMath.voxelCount(GRID), largest, #saved, seconds)
end

-- Every voxel partly eaten: the largest save that can exist.
function tests.worstLoad(player, plot)
	plot.busy = true
	local saved = PlotService.serialize(plot)
	plot.savedHoles = saved
	local random = Random.new(3)
	local levels = buffer.create(DigMath.voxelCount(GRID))
	for index = 0, buffer.len(levels) - 1 do
		buffer.writeu8(levels, index, random:NextInteger(1, DigMath.FULL_LEVEL - 1))
	end
	local worst = Base64.encode(ChunkMask.encode(levels, GRID))
	task.wait()
	local started = os.clock()
	PlotService.restore(plot, worst)
	report(player, "result.worstLoad", #worst, os.clock() - started)
	PlotService.restore(plot, saved)
	plot.savedHoles = nil
end

-- Skips ahead: digests exactly the price of the next tool.
function tests.grant(player, _plot)
	local data = DataService.get(player)
	local tool = data and Economy.tool(Tools, data.planet, data.tool + 1)
	if data and tool then
		StomachService.gain(player, data, (tool :: any).price or 0)
	end
	report(player, "result.grant")
end

function tests.reset(player, plot)
	plot.busy = true
	PlotService.restore(plot, "")
	report(player, "result.reset")
end

-- Studio, and the account that owns the published place.
function SpikeService.isDeveloper(player: Player): boolean
	return RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
end

function SpikeService.run(player: Player, name: unknown)
	if not SpikeService.isDeveloper(player) then
		return
	end
	local test = if type(name) == "string" then tests[name] else nil
	local plot = PlotService.get(player)
	if not test or not plot then
		return
	end
	if running or plot.busy then
		report(player, "hud.busy")
		return
	end
	running = true
	report(player, "result.running", "test." .. name :: string)

	-- Rebuilding the cake under a character would drop it, so it waits on the platform.
	local rebuilds = name == "reload" or name == "worstLoad" or name == "reset"
	if rebuilds then
		PlotService.goUp(player)
	end
	local ok, problem = pcall(test, player, plot)
	if not ok then
		warn(problem)
		report(player, "result.failed", tostring(problem))
	end
	if rebuilds then
		plot.busy = false
	end
	running = false
end

-- Sends server rate and bite values to every player.
function SpikeService.start(getPlayers: () -> { Player })
	local frames = 0
	RunService.Heartbeat:Connect(function()
		frames += 1
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(Config.STATUS_SECONDS)
			local now = os.clock()
			local rate = frames / (now - last)
			frames, last = 0, now
			for _, player in getPlayers() do
				local plot = PlotService.get(player)
				if plot and SpikeService.isDeveloper(player) then
					local bite = DigService.lastBite(player)
					Net.get("Report"):FireClient(player, "status", {
						rate,
						if bite then bite.milliseconds else 0,
						if bite then bite.voxels else 0,
						PlotService.eatenShare(plot) * 100,
					})
				end
			end
		end
	end)
end

return SpikeService
