--!native
--!optimize 2
-- Economy simulation: a bot really digs a whole planet with DigMath and buys everything from Config.
-- Run with: lune run tests/simulate [seeds or from-to] [slow|normal|fast] [guests] [quiet]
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

	-- The crumb rain must never be needed in a normal game.
	local rescues = 0
	local function needsRain()
		local nextTool = Economy.tool(Tools, "cakeEarth", tier + 1)
		if not nextTool then
			return false
		end
		local possible = calories + stomachCalories
		for layer = 1, Tools[tier].maxLayer do
			local content = Layers[layer].thickness * GRID.sizeX * GRID.sizeZ * (if guests then 1 - GUEST_SHARE else 1)
			possible += (content - eatenByLayer[layer]) * Layers[layer].calories
		end
		return possible < nextTool.price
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
			if needsRain() then
				rescues += 1
			end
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
		local result = DigMath.apply(levels, GRID, bite, layerByY, tool.maxLayer, (capacity - stomachVolume) * 256)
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
		stomachVolume += volume
		stomachCalories += gained
		digest(math.min(stomachVolume, speed * auto * interval))
		if auto > 0 then
			shop()
		end
	end
	log.rescues = rescues
	log.seconds, log.lifetime, log.tier, log.upgrades = seconds, lifetime, tier, upgrades
	log.eatenByLayer, log.share, log.scale = eatenByLayer, eaten / TOTAL, Growth.scale(lifetime, Balance.Growth)
	return log
end

local first, last = string.match(process.args[1] or "4", "^(%d+)%-(%d+)$")
first, last = tonumber(first) or 1, tonumber(last) or tonumber(process.args[1]) or 4
local kind = process.args[2] or "normal"
local guests = table.find(process.args, "guests") ~= nil
local quiet = table.find(process.args, "quiet") ~= nil
local failures, count = 0, last - first + 1
local shortest, longest, sum = math.huge, 0, 0
local second, secondLongest = 0, 0
for seed = first, last do
	local run = simulate(seed, FOCUS[kind], guests)
	local minutes = run.seconds / 60
	shortest, longest, sum = math.min(shortest, minutes), math.max(longest, minutes), sum + minutes
	local bought = if run.tools[2] then run.tools[2].seconds / 60 else math.huge
	second, secondLongest = second + bought, math.max(secondLongest, bought)
	if run.share < DONE_SHARE or run.tier < 5 or run.eatenByLayer[5] == 0 or run.rescues > 0 then
		failures += 1
		print("seed " .. seed .. " did not finish the planet without help")
	end
	if quiet then
		continue
	end
	print(string.format("== seed %d: %.0f min, calories %.3g, size %.1f", seed, minutes, run.lifetime, run.scale))
	for tier = 2, run.tier do
		local tool = run.tools[tier]
		print(
			string.format(
				"  tool %d at %6.1f min, size %4.1f, eaten %4.1f %%, upgrades %d/%d/%d | %.1f voxels/bite, %d trips",
				tier,
				tool.seconds / 60,
				Growth.scale(tool.lifetime, Balance.Growth),
				tool.eaten / TOTAL * 100,
				tool.upgrades.stomach,
				tool.upgrades.digestion,
				tool.upgrades.auto,
				run.volume[tier] / math.max(1, run.bites[tier]),
				run.trips[tier]
			)
		)
	end
end
print(
	string.format(
		"%s%s: %d runs, %d failed, planet %.0f min (%.0f to %.0f), second tool %.1f min (longest %.1f)",
		kind,
		if guests then " with guests" else "",
		count,
		failures,
		sum / count,
		shortest,
		longest,
		second / count,
		secondLongest
	)
)
process.exit(if failures > 0 then 1 else 0)
