-- Unit tests of the pure logic. Run with: lune run tests/run
local process = require("@lune/process")

local Base64 = require("../src/shared/Core/Base64")
local ChunkMask = require("../src/shared/Core/ChunkMask")
local DigMath = require("../src/shared/Core/DigMath")
local Economy = require("../src/shared/Core/Economy")
local Format = require("../src/shared/Core/Format")
local Growth = require("../src/shared/Core/Growth")
local Migrations = require("../src/shared/Core/Migrations")
local Stomach = require("../src/shared/Core/Stomach")
local Tutorial = require("../src/shared/Core/Tutorial")
local Balance = require("../src/shared/Config/Balance")
local Layers = require("../src/shared/Config/Layers")
local Tools = require("../src/shared/Config/Tools")
local Upgrades = require("../src/shared/Config/Upgrades")
local de = require("../src/shared/Locale/de")
local en = require("../src/shared/Locale/en")

local PLOT = { sizeX = 128, sizeY = 64, sizeZ = 128, voxelSize = 4 }
local SMALL = { sizeX = 32, sizeY = 32, sizeZ = 32, voxelSize = 4 }
local DATASTORE_LIMIT = 4194304
local VOLUME_TOLERANCE = 0.05

local passed, failed = 0, 0
local function test(name, run)
	local ok, problem = pcall(run)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		failed += 1
		print("FAIL  " .. name .. "\n      " .. tostring(problem))
	end
end

local function flatLayers(grid, layer)
	return table.create(grid.sizeY, layer)
end

local function totalUnits(levels)
	local sum = 0
	for index = 0, buffer.len(levels) - 1 do
		sum += DigMath.levelToUnits(buffer.readu8(levels, index))
	end
	return sum
end

local function same(a, b)
	return buffer.tostring(a) == buffer.tostring(b)
end

local function biteOf(tool, x, y, z, dx, dy, dz)
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	return DigMath.newBite(
		tool.shape,
		tool.half[1],
		tool.half[2],
		tool.half[3],
		x,
		y,
		z,
		dx / length,
		dy / length,
		dz / length
	)
end

local function roundTrip(levels, grid)
	local text = Base64.encode(ChunkMask.encode(levels, grid))
	local restored = ChunkMask.decode(Base64.decode(text), grid)
	assert(same(levels, restored), "levels changed")
	return text
end

-- A plot dug like a player would: bites of every tool wandering through the cake.
local function dugPlot(seed, bites)
	math.randomseed(seed)
	local levels = DigMath.newLevels(PLOT)
	local layers = flatLayers(PLOT, 1)
	local removed = 0
	for number = 1, bites do
		local tool = Tools[number % #Tools + 1]
		local bite = biteOf(
			tool,
			math.random() * 512,
			math.random() * 256,
			math.random() * 512,
			math.random() - 0.5,
			math.random() - 0.5,
			math.random() - 0.4999
		)
		removed += DigMath.apply(levels, PLOT, bite, layers, 5).removedUnits
	end
	return levels, removed
end

test("DigMath: every tool removes its volume within 5 %, straight and tilted", function()
	local worst = 0
	for _, tool in Tools do
		local expected = DigMath.shapeVolume(tool.shape, tool.half[1], tool.half[2], tool.half[3]) / 64
		for _, direction in { { 0, -1, 0 }, { 1, 0, 0 }, { 1, -1, 0 }, { 0.3, -0.8, 0.5 }, { -0.7, 0.1, 0.4 } } do
			for _, offset in { { 0, 0, 0 }, { 2, 2, 2 }, { 0.7, 1.9, 3.1 }, { 3.3, 0.4, 1.2 } } do
				local levels = DigMath.newLevels(SMALL)
				local bite = biteOf(
					tool,
					64 + offset[1],
					64 + offset[2],
					64 + offset[3],
					direction[1],
					direction[2],
					direction[3]
				)
				local result = DigMath.apply(levels, SMALL, bite, flatLayers(SMALL, 1), 1)
				local deviation = math.abs(result.removedUnits / 256 / expected - 1)
				worst = math.max(worst, deviation)
				assert(deviation < VOLUME_TOLERANCE, `{tool.id}: {deviation * 100} %`)
			end
		end
	end
	print(string.format("      worst deviation %.2f %%", worst * 100))
end)

test("DigMath: reported volume equals the volume missing afterwards", function()
	local levels, removed = dugPlot(7, 400)
	assert(totalUnits(levels) + removed == DigMath.voxelCount(PLOT) * 256)
end)

test("DigMath: air gives 0", function()
	local levels = DigMath.newLevels(SMALL)
	local layers = flatLayers(SMALL, 1)
	local bite = biteOf(Tools[4], 64, 64, 64, 0.3, -1, 0.2)
	local first = DigMath.apply(levels, SMALL, bite, layers, 1).removedUnits
	assert(first > 0)
	-- Partly eaten voxels at the edge still give their rest, but never more than is left.
	local total = first
	for _ = 1, 200 do
		total += DigMath.apply(levels, SMALL, bite, layers, 1).removedUnits
	end
	assert(totalUnits(levels) + total == DigMath.voxelCount(SMALL) * 256)
	buffer.fill(levels, 0, 0)
	local air = DigMath.apply(levels, SMALL, bite, layers, 1)
	assert(air.removedUnits == 0 and not air.changed)
end)

test("DigMath: small tools never get stuck on one spot", function()
	local levels = DigMath.newLevels(SMALL)
	local layers = flatLayers(SMALL, 1)
	local bite = biteOf(Tools[1], 64.7, 63.9, 65.1, 0.2, -1, 0.1)
	DigMath.apply(levels, SMALL, bite, layers, 1)
	assert(DigMath.apply(levels, SMALL, bite, layers, 1).removedUnits > 0)
end)

test("DigMath: harder layers stay", function()
	local levels = DigMath.newLevels(SMALL)
	local layers = table.create(32, 1)
	for y = 1, 16 do
		layers[y] = 2
	end
	local result = DigMath.apply(levels, SMALL, biteOf(Tools[4], 64, 64, 64, 0, -1, 0), layers, 1)
	assert(result.blocked and result.removedUnits > 0 and result.removedByLayer[2] == nil)
	for index = 0, 32 * 32 * 16 - 1 do
		assert(buffer.readu8(levels, index) == 255)
	end
end)

test("DigMath: bites at and beyond the edge stay inside the plot", function()
	local levels = DigMath.newLevels(SMALL)
	local layers = flatLayers(SMALL, 1)
	for _, at in { -300, -10, 0, 128, 137, 900 } do
		DigMath.apply(levels, SMALL, biteOf(Tools[5], at, at, at, 1, 0, 0), layers, 1)
	end
	assert(buffer.len(levels) == 32 ^ 3)
end)

test("ChunkMask: untouched and fully eaten", function()
	local levels = DigMath.newLevels(PLOT)
	assert(#roundTrip(levels, PLOT) == 8)
	buffer.fill(levels, 0, 0)
	roundTrip(levels, PLOT)
end)

test("ChunkMask: dug plots come back identical, also after several rejoins", function()
	for seed = 1, 5 do
		local levels = dugPlot(seed, 100 * seed)
		local text = roundTrip(levels, PLOT)
		for _ = 1, 3 do
			assert(roundTrip(ChunkMask.decode(Base64.decode(text), PLOT), PLOT) == text)
		end
		print(string.format("      %d bites: %d characters", 100 * seed, #text))
	end
end)

test("Rejoin: the next bite gives exactly as much as without a rejoin", function()
	local levels = DigMath.newLevels(PLOT)
	local layers = flatLayers(PLOT, 1)
	local bite = biteOf(Tools[1], 200.3, 251.7, 199.1, 0.2, -1, 0.1)
	DigMath.apply(levels, PLOT, bite, layers, 1)
	local restored = ChunkMask.decode(ChunkMask.encode(levels, PLOT), PLOT)
	local after = DigMath.apply(restored, PLOT, bite, layers, 1).removedUnits
	assert(after == DigMath.apply(levels, PLOT, bite, layers, 1).removedUnits)
end)

test("ChunkMask: worst case fits the DataStore limit", function()
	math.randomseed(1)
	local levels = DigMath.newLevels(PLOT)
	for index = 0, buffer.len(levels) - 1 do
		buffer.writeu8(levels, index, math.random(1, 254))
	end
	local started = os.clock()
	local text = roundTrip(levels, PLOT)
	assert(#text < DATASTORE_LIMIT / 2)
	print(string.format("      %d characters, encode and decode %.0f ms", #text, (os.clock() - started) * 1000))
end)

test("ChunkMask: damaged data is rejected", function()
	local data = ChunkMask.encode(dugPlot(3, 50), PLOT)
	local cut = buffer.create(buffer.len(data) - 1)
	buffer.copy(cut, 0, data, 0, buffer.len(cut))
	assert(not pcall(ChunkMask.decode, cut, PLOT))
	assert(not pcall(ChunkMask.decode, data, SMALL))
	assert(not pcall(ChunkMask.decode, buffer.create(0), PLOT))
	assert(not pcall(Base64.decode, "ab!="))
end)

test("Base64: known values", function()
	for plain, coded in { [""] = "", f = "Zg==", fo = "Zm8=", foo = "Zm9v", foobar = "Zm9vYmFy" } do
		assert(Base64.encode(buffer.fromstring(plain)) == coded)
		assert(buffer.tostring(Base64.decode(coded)) == plain)
	end
end)

test("DigMath: a bite never removes more than fits into the stomach", function()
	for _, tool in Tools do
		for _, limit in { 1, 40, 255, 256, 700.5, 5000 } do
			local levels = DigMath.newLevels(SMALL)
			local before = totalUnits(levels)
			local bite = biteOf(tool, 64, 64, 64, 0.3, -0.8, 0.5)
			local result = DigMath.apply(levels, SMALL, bite, flatLayers(SMALL, 1), 1, limit)
			assert(result.removedUnits <= limit, tool.id)
			assert(before - totalUnits(levels) == result.removedUnits, tool.id)
		end
	end
	local levels = DigMath.newLevels(SMALL)
	local result = DigMath.apply(levels, SMALL, biteOf(Tools[5], 64, 64, 64, 0, -1, 0), flatLayers(SMALL, 1), 1, 0)
	assert(result.removedUnits == 0 and not result.changed)
end)

test("Stomach: fills, blocks when full and digests everything exactly once", function()
	local contents = { 0, 0, 0 }
	local calories = { 1, 3, 8 }
	assert(Stomach.free(contents, 10, 0.02) == 2560)
	Stomach.add(contents, { [1] = 1280, [3] = 1270 })
	assert(Stomach.free(contents, 10, 0.02) == 0, "almost full counts as full")
	local gained = 0
	for _ = 1, 40 do
		gained += Stomach.digest(contents, 0.5, calories)
	end
	assert(math.abs(gained - (1280 + 1270 * 8) / 256) < 1e-6, gained)
	assert(Stomach.units(contents) == 0)
	assert(Stomach.digest(contents, 5, calories) == 0)
end)

test("Economy: crumb rain only when the next tool is out of reach", function()
	local calories = { 1, 3 }
	assert(Economy.shortfall(100, 50, { 0, 0 }, { 256 * 50, 0 }, calories, 1) == 0)
	assert(
		Economy.shortfall(100, 50, { 0, 0 }, { 256 * 40, 256 * 999 }, calories, 1) == 10,
		"harder layers do not count"
	)
	assert(Economy.shortfall(100, 50, { 0, 256 * 2 }, { 256 * 40, 0 }, calories, 1) == 4, "stomach counts")
end)

test("Migrations: version 1 gets empty progress and keeps its holes", function()
	local data = { version = 1, holes = "abc" }
	Migrations.run(data, Balance.Data.VERSION)
	assert(data.version == 2 and data.holes == "abc" and data.calories == 0 and data.tool == 1)
	assert(data.lifetimeCalories == 0 and data.upgrades.stomach == 0 and #data.stomach == #Layers)
	assert(data.planet == "cakeEarth")
	assert(not pcall(Migrations.run, { version = 99 }, Balance.Data.VERSION), "newer saves must be refused")
end)

test("Format: numbers and sizes", function()
	local cases = { [0] = "0", [12.7] = "12", [999] = "999", [1000] = "1K", [1290] = "1,2K", [70000] = "70K" }
	cases[899999] = "899K"
	cases[1.25e6] = "1,2M"
	cases[3e15] = "3000T"
	for value, text in cases do
		assert(Format.number(value, ",") == text, Format.number(value, ","))
	end
	assert(Format.size(0.05, ".") == "5 cm", Format.size(0.05, "."))
	assert(Format.size(3.75, ".") == "3.7 m", Format.size(3.75, "."))
	assert(Format.size(2100, ",") == "2,1 km", Format.size(2100, ","))
end)

test("Tutorial: leads from the first bite to the second tool", function()
	local input = {
		lifetimeCalories = 0,
		calories = 0,
		tool = 1,
		stomachShare = 0,
		full = false,
		atStation = true,
		upgrades = 0,
		upgradePrice = 80,
		toolPrice = 400,
	}
	local function expect(key, button)
		local gotKey, gotButton = Tutorial.step(input)
		assert(gotKey == key and gotButton == button, tostring(gotKey))
	end
	expect("tutorial.dig", nil)
	input.atStation, input.stomachShare = false, 0.3
	expect("tutorial.eat", nil)
	input.stomachShare, input.full = 1, true
	expect("tutorial.full", "up")
	input.atStation = true
	expect("tutorial.digest", nil)
	input.stomachShare, input.full, input.calories, input.lifetimeCalories = 0, false, 150, 150
	expect("tutorial.buyUpgrade", "shop")
	input.calories, input.upgrades = 70, 1
	expect(nil, nil)
	input.calories = 400
	expect("tutorial.buyTool", "shop")
	input.tool = 2
	expect(nil, nil)
end)

test("Growth: size is continuous, never falls and stays in its limits", function()
	local last = Growth.scale(0, Balance.Growth)
	assert(last == Balance.Growth.MIN_SCALE)
	for exponent = 0, 15, 0.01 do
		local scale = Growth.scale(10 ^ exponent, Balance.Growth)
		assert(scale >= last and scale - last < 0.1 and scale <= Balance.Growth.MAX_SCALE)
		last = scale
	end
	assert(last == Balance.Growth.MAX_SCALE)
end)

test("Economy: every layer holds three times the next tool, even after guests", function()
	for index = 1, #Layers - 1 do
		local content = Layers[index].thickness * PLOT.sizeX * PLOT.sizeZ * Layers[index].calories * 0.75
		assert(content >= 3 * Tools[index + 1].price, Layers[index].id)
	end
end)

test("Economy: upgrade values and prices rise and end", function()
	for id, upgrade in Upgrades do
		for level = 0, upgrade.levels - 1 do
			assert(Economy.upgradeValue(upgrade, level + 1) > Economy.upgradeValue(upgrade, level), id)
			if level > 0 then
				assert(Economy.upgradePrice(upgrade, level) > Economy.upgradePrice(upgrade, level - 1), id)
			end
		end
		assert(Economy.upgradePrice(upgrade, upgrade.levels) == nil, id)
	end
end)

test("Growth: steps reach the target and never pass the limits", function()
	local scale = Balance.Growth.MIN_SCALE
	for _ = 1, 100 do
		local nextScale = Growth.step(scale, 99, Balance.Growth)
		assert(nextScale >= scale and nextScale <= Balance.Growth.MAX_SCALE)
		assert(nextScale / scale <= Balance.Growth.MAX_STEP_FACTOR + 1e-9)
		scale = nextScale
	end
	assert(scale == Balance.Growth.MAX_SCALE)
	for _ = 1, 100 do
		scale = Growth.step(scale, 0, Balance.Growth)
	end
	assert(scale == Balance.Growth.MIN_SCALE)
end)

test("Config: layers fill the plot, texts exist in both languages", function()
	local height = 0
	for _, layer in Layers do
		height += layer.thickness
		assert(de["layer." .. layer.id])
	end
	assert(height == Balance.Plot.SIZE_Y)
	for _, tool in Tools do
		assert(de["tool." .. tool.id] and tool.maxLayer <= #Layers)
	end
	for key in de do
		assert(en[key], key)
	end
	for key in en do
		assert(de[key], key)
	end
end)

test("Speed: excavator and drill bites", function()
	for _, index in { 5, 10 } do
		local levels = DigMath.newLevels(PLOT)
		local layers = flatLayers(PLOT, 1)
		local slowest, sum = 0, 0
		for number = 1, 50 do
			local bite = biteOf(Tools[index], 40 + number * 8, 128, 256, 0.3, -1, 0.4)
			local started = os.clock()
			DigMath.apply(levels, PLOT, bite, layers, 1)
			local elapsed = os.clock() - started
			slowest = math.max(slowest, elapsed)
			sum += elapsed
		end
		print(string.format("      %s: mean %.2f ms, max %.2f ms (Lune)", Tools[index].id, sum * 20, slowest * 1000))
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
