--!strict
-- Brings saved data of older versions to the current one. No Roblox APIs.

local Migrations = {}

-- steps[n] turns version n into version n + 1.
local steps: { (any) -> () } = {
	-- 1 -> 2: progress was added. The template fills in everything that is missing.
	function(data)
		data.calories = 0
		data.lifetimeCalories = 0
		data.planet = "cakeEarth"
		data.tool = 1
		data.upgrades = { stomach = 0, digestion = 0, auto = 0 }
		data.stomach = { 0, 0, 0, 0, 0 }
	end,
}

-- Changes the data in place. Fails for data from a newer game version, which must not be overwritten.
function Migrations.run(data: any, current: number)
	assert(type(data.version) == "number" and data.version <= current, "save comes from a newer version")
	while data.version < current do
		steps[data.version](data)
		data.version += 1
	end
end

return Migrations
