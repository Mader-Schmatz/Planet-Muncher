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

return Economy
