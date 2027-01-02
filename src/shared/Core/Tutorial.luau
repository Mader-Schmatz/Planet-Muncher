--!strict
-- Chooses the one hint a player needs right now. Derived from the progress, so nothing has to be saved.

local Tutorial = {}

export type Input = {
	lifetimeCalories: number,
	calories: number,
	tool: number,
	stomachShare: number,
	full: boolean,
	atStation: boolean,
	upgrades: number, -- bought upgrade levels
	upgradePrice: number?, -- cheapest upgrade
	toolPrice: number?,
}

-- Returns the text key and the button that should pulse.
function Tutorial.step(input: Input): (string?, string?)
	if input.tool > 1 then
		return nil, nil
	end
	if input.toolPrice and input.calories >= input.toolPrice then
		return "tutorial.buyTool", "shop"
	end
	if input.atStation and input.stomachShare > 0 then
		return "tutorial.digest", nil
	end
	if input.full then
		return "tutorial.full", "up"
	end
	if input.upgrades == 0 and input.upgradePrice and input.calories >= input.upgradePrice then
		return "tutorial.buyUpgrade", "shop"
	end
	if input.lifetimeCalories == 0 then
		return if input.stomachShare == 0 then "tutorial.dig" else "tutorial.eat", nil
	end
	return nil, nil
end

return Tutorial
