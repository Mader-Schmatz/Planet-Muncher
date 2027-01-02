--!strict
-- Prices and values of upgrades. No Roblox APIs.

local Economy = {}

-- Level 0 is the free start. Values and prices grow by a fixed factor per level.
export type Upgrade = {
	levels: number,
	start: number, -- value at level 0
	first: number, -- value at level 1
	factor: number, -- value growth per further level
	price: number, -- price of level 1
	priceFactor: number,
}

function Economy.upgradeValue(upgrade: Upgrade, level: number): number
	if level <= 0 then
		return upgrade.start
	end
	return upgrade.first * upgrade.factor ^ (math.min(level, upgrade.levels) - 1)
end

-- Price of the next level, nil once everything is bought. Rounded to two digits so it reads well.
function Economy.upgradePrice(upgrade: Upgrade, level: number): number?
	if level >= upgrade.levels then
		return nil
	end
	local price = upgrade.price * upgrade.priceFactor ^ level
	local step = 10 ^ math.max(0, math.floor(math.log10(price)) - 1)
	return math.floor(price / step + 0.5) * step
end

-- The tool of a planet and tier, nil past the last tier.
function Economy.tool<T>(tools: { T }, planetId: string, tier: number): T?
	for _, tool in tools :: { any } do
		if tool.planetId == planetId and tool.tier == tier then
			return tool
		end
	end
	return nil
end

-- Calories missing for the next tool after eating everything within reach. Above 0 the player would be stuck.
-- remainingUnits and stomachUnits hold 1/256 voxels per layer.
function Economy.shortfall(
	price: number,
	calories: number,
	stomachUnits: { number },
	remainingUnits: { number },
	caloriesByLayer: { number },
	maxLayer: number
): number
	local possible = calories
	for layer, value in caloriesByLayer do
		local units = stomachUnits[layer] or 0
		if layer <= maxLayer then
			units += remainingUnits[layer]
		end
		possible += units / 256 * value
	end
	return math.max(0, price - possible)
end

return Economy
