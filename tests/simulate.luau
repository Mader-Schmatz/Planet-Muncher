--!native
--!optimize 2
-- Economy simulation: a bot really digs a whole planet with DigMath and buys everything from Config.
-- Run with: lune run tests/simulate [seeds] [slow|normal|fast] [guests]
local process = require("@lune/process")

local Balance = require("../src/shared/Config/Balance")
local DigMath = require("../src/shared/Core/DigMath")
local Economy = require("../src/shared/Core/Economy")
local Growth = require("../src/shared/Core/Growth")
local Layers = require("../src/shared/Config/Layers")
local Tools = require("../src/shared/Config/Tools")
local Upgrades = require("../src/shared/Config/Upgrades")

local GRID = { sizeX = 128, sizeY = 64, sizeZ = 128, voxelSize = 4 }
local TOTAL = DigMath.voxelCount(GRID)
local GUEST_SHARE = 0.25
local DONE_SHARE = 0.8
local MAX_SECONDS = 6 * 3600

-- Share of the time in which a player really bites while the stomach has room.
local FOCUS = { slow = 0.5, normal = 0.7, fast = 0.85 }
local TRIP_SECONDS = 3 -- press "to the top", look around, start walking
local NEARLY_FULL = 0.05 -- free share of the stomach at which the player goes up
local SAVE_SHARE = 0.25 -- an upgrade may cost at most this share of the next tool

local layerByY = {}
do
	local top = GRID.sizeY
	for index, layer in Layers do
		for y = top - layer.thickness, top - 1 do
			layerByY[y + 1] = index
		end
		top -= layer.thickness
	end
end

local function simulate(seed, focus, guests)
	local random = Random and Random.new(seed)
	math.randomseed(seed)
	local rnd = if random
		then function()
			return random:NextNumber()
		end
		else math.random
	local levels = DigMath.newLevels(GRID)
	local eaten = 0
	local tops = buffer.create(GRID.sizeX * GRID.sizeZ)
	buffer.fill(tops, 0, GRID.sizeY)
	if guests then -- worst case: the guests eat their whole share of every layer first
		local cut = GRID.sizeX * GUEST_SHARE
		for y = 0, GRID.sizeY - 1 do
			for z = 0, GRID.sizeZ - 1 do
				buffer.fill(levels, DigMath.index(GRID, 0, y, z), 0, cut)
			end
		end
		for z = 0, GRID.sizeZ - 1 do
			buffer.fill(tops, z * GRID.sizeX, 0, cut)
		end
		eaten = TOTAL * GUEST_SHARE
	end

	local tier, seconds, calories, lifetime = 1, 0, 0, 0
	local upgrades = { stomach = 0, digestion = 0, auto = 0 }
	local stomachVolume, stomachCalories = 0, 0
	local patchX, patchZ = 64, 6
	local log = { tools = {}, bites = {}, volume = {}, trips = {}, calories = {} }
	local eatenByLayer = table.create(#Layers, 0)
	log.bites[1], log.volume[1], log.trips[1] = 0, 0, 0

	local function top(x, z)
		return buffer.readu8(tops, x + z * GRID.sizeX) -- number of rows up to the highest cake, 0 if empty
	end

	-- Worth of digging at a column: dense layers first, then height.
	local function score(x, z, tool)
		local rows = top(x, z)
		if rows == 0 or layerByY[rows] > tool.maxLayer then
			return -1
		end
		return Layers[layerByY[rows]].calories + rows / GRID.sizeY * 0.5
	end

	local function spot(tool, radius)
		local best, bestX, bestZ = -1, 0, 0
		for _ = 1, 14 do
			local x = math.clamp(math.floor(patchX + (rnd() * 2 - 1) * radius), 0, GRID.sizeX - 1)
			local z = math.clamp(math.floor(patchZ + (rnd() * 2 - 1) * radius), 0, GRID.sizeZ - 1)
			local value = score(x, z, tool)
			if value > best then
				best, bestX, bestZ = value, x, z
			end
		end
		return best, bestX, bestZ
	end

	local function movePatch(tool, radius)
		local best, oldX, oldZ = -math.huge, patchX, patchZ
		local bestX, bestZ = oldX, oldZ
		for _ = 1, 12 do
			local x, z = math.floor(rnd() * GRID.sizeX), math.floor(rnd() * GRID.sizeZ)
			local value = 0
			for _ = 1, 8 do
				local cx = math.clamp(math.floor(x + (rnd() * 2 - 1) * radius), 0, GRID.sizeX - 1)
				local cz = math.clamp(math.floor(z + (rnd() * 2 - 1) * radius), 0, GRID.sizeZ - 1)
				value += math.max(0, score(cx, cz, tool))
			end
			value *= 1 - 0.5 * z / GRID.sizeZ -- near the station is better
			if value > best then
				best, bestX, bestZ = value, x, z
			end
		end
		patchX, patchZ = bestX, bestZ
	end

	local function shop()
		while true do
			local nextTool = Tools[tier + 1]
			local hasNext = nextTool and nextTool.planetId == "cakeEarth"
			if hasNext and calories >= nextTool.price then
				calories -= nextTool.price
				tier += 1
				log.tools[tier] =
					{ seconds = seconds, lifetime = lifetime, upgrades = table.clone(upgrades), eaten = eaten }
				log.bites[tier], log.volume[tier], log.trips[tier] = 0, 0, 0
				continue
			end
			local limit = if hasNext then nextTool.price * SAVE_SHARE else math.huge
			local cheapest, cost = nil, math.huge
			for id, level in upgrades do
				local price = Economy.upgradePrice(Upgrades[id], level)
				if price and price < cost then
					cheapest, cost = id, price
				end
			end
			if not cheapest or cost > limit or cost > calories then
				return
			end
			calories -= cost
			upgrades[cheapest] += 1
		end
	end

	local function digest(volume)
		if volume <= 0 then
			return
		end
		local share = math.min(1, volume / stomachVolume)
		local gained = stomachCalories * share
		stomachCalories -= gained
		stomachVolume = math.max(0, stomachVolume - volume)
		calories += gained
		lifetime += gained
	end

	local empty = 0
	while eaten < TOTAL * DONE_SHARE and seconds < MAX_SECONDS do
		local tool = Tools[tier]
		local scale = Growth.scale(lifetime, Balance.Growth)
		local stats = Growth.stats(scale, Balance.Growth)
		local radius = math.max(3, stats.reach / GRID.voxelSize * 0.7)
		local capacity = Economy.upgradeValue(Upgrades.stomach, upgrades.stomach)
		local speed = Economy.upgradeValue(Upgrades.digestion, upgrades.digestion)
		local auto = Economy.upgradeValue(Upgrades.auto, upgrades.auto)

		if capacity - stomachVolume < capacity * NEARLY_FULL then
			seconds += TRIP_SECONDS + stomachVolume / speed
			digest(stomachVolume)
			stomachVolume, stomachCalories = 0, 0
			log.trips[tier] += 1
			shop()
			movePatch(Tools[tier], radius)
			seconds += (16 + patchZ * GRID.voxelSize) / stats.walkSpeed
			continue
		end

		local value, x, z = spot(tool, radius)
		-- Leaves a patch once only poor cake is left there.
		if value < 0 or (value < Layers[math.max(1, tool.maxLayer - 1)].calories and rnd() < 0.05) then
			local beforeX, beforeZ = patchX, patchZ
			movePatch(tool, radius)
			local walked = math.sqrt((patchX - beforeX) ^ 2 + (patchZ - beforeZ) ^ 2) * GRID.voxelSize
			seconds += walked / stats.walkSpeed
			empty += 1
			if empty > 3000 then
				break
			end
			continue
		end

		local angle, tilt = rnd() * math.pi * 2, rnd() * 0.9
		local dx, dy, dz = math.sin(tilt) * math.cos(angle), -math.cos(tilt), math.sin(tilt) * math.sin(angle)
		local rows = top(x, z)
		local depth = tool.half[3] * Balance.Dig.PENETRATION
		local fill = DigMath.levelToOccupancy(buffer.readu8(levels, DigMath.index(GRID, x, rows - 1, z)))
		local bite = DigMath.newBite(
			tool.shape,
			tool.half[1],
			tool.half[2],
			tool.half[3],
			(x + rnd()) * 4 + dx * depth,
			(rows - 1 + fill) * 4 + dy * depth,
			(z + rnd()) * 4 + dz * depth,
			dx,
			dy,
			dz
		)
		local result = DigMath.apply(levels, GRID, bite, layerByY, tool.maxLayer)
		local interval = Growth.biteSeconds(tool.cooldown, scale, Balance.Growth) / focus
		seconds += interval
		log.bites[tier] += 1
		for cz = result.minZ, result.maxZ do
			for cx = result.minX, result.maxX do
				local row = top(cx, cz)
				while row > 0 and buffer.readu8(levels, DigMath.index(GRID, cx, row - 1, cz)) == 0 do
					row -= 1
				end
				buffer.writeu8(tops, cx + cz * GRID.sizeX, row)
			end
		end
		local volume, gained = 0, 0
		for layer, units in result.removedByLayer do
			volume += units / 256
			gained += units / 256 * Layers[layer].calories
			eatenByLayer[layer] += units / 256
		end
		eaten += volume
		log.volume[tier] += volume
		-- What does not fit is lost here. The game limits the bite instead, so this errs on the slow side.
		local fits = if volume > 0 then math.min(1, (capacity - stomachVolume) / volume) else 0
		stomachVolume += volume * fits
		stomachCalories += gained * fits
		digest(math.min(stomachVolume, speed * auto * interval))
		if auto > 0 then
			shop()
		end
	end
	log.seconds, log.lifetime, log.tier, log.upgrades = seconds, lifetime, tier, upgrades
	log.eatenByLayer, log.share, log.scale = eatenByLayer, eaten / TOTAL, Growth.scale(lifetime, Balance.Growth)
	return log
end

local seeds = tonumber(process.args[1]) or 4
local kind = process.args[2] or "normal"
local guests = process.args[3] == "guests"
local failures = 0
for seed = 1, seeds do
	local run = simulate(seed, FOCUS[kind], guests)
	print(
		string.format(
			"== %s%s seed %d: %.0f min, eaten %.1f %%, calories %.3g, size %.1f, upgrades %d/%d/%d",
			kind,
			if guests then " guests" else "",
			seed,
			run.seconds / 60,
			run.share * 100,
			run.lifetime,
			run.scale,
			run.upgrades.stomach,
			run.upgrades.digestion,
			run.upgrades.auto
		)
	)
	for tier = 1, run.tier do
		local bought = run.tools[tier]
			or { seconds = 0, lifetime = 0, upgrades = { stomach = 0, digestion = 0, auto = 0 }, eaten = 0 }
		print(
			string.format(
				"  tool %d at %6.1f min, size %4.1f, calories %.3g, eaten %4.1f %%, upgrades %d/%d/%d | %d bites, %.1f voxels/bite, %d trips",
				tier,
				bought.seconds / 60,
				Growth.scale(bought.lifetime, Balance.Growth),
				bought.lifetime,
				bought.eaten / TOTAL * 100,
				bought.upgrades.stomach,
				bought.upgrades.digestion,
				bought.upgrades.auto,
				run.bites[tier],
				run.volume[tier] / math.max(1, run.bites[tier]),
				run.trips[tier]
			)
		)
	end
	if run.share < DONE_SHARE or run.tier < 5 then
		failures += 1
	end
end
if failures > 0 then
	print(failures .. " runs did not finish the planet")
	process.exit(1)
end
