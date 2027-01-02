--!strict
-- Digests stomach contents into calories, lets crumbs rain for stuck players and sends the state to the client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local DigMath = require(Shared.Core.DigMath)
local Economy = require(Shared.Core.Economy)
local Layers = require(Shared.Config.Layers)
local Net = require(Shared.Net)
local Stomach = require(Shared.Core.Stomach)
local Tools = require(Shared.Config.Tools)
local Types = require(Shared.Types)
local Upgrades = require(Shared.Config.Upgrades)
local DataService = require(script.Parent.DataService)
local GrowthService = require(script.Parent.GrowthService)
local PlotService = require(script.Parent.PlotService)

local StomachService = {}

local caloriesByLayer: { number } = {}
for index, layer in Layers do
	caloriesByLayer[index] = layer.calories
end

local dirty: { [Player]: boolean } = {}
local atStation: { [Player]: boolean } = {}
local raining: { [Player]: boolean } = {}
local lastBite: { [Player]: number } = {}

function StomachService.capacity(data: Types.PlayerData): number
	return Economy.upgradeValue(Upgrades.stomach, data.upgrades.stomach)
end

-- Marks the state for the next update to the client.
function StomachService.changed(player: Player)
	dirty[player] = true
end

-- Large characters reach the cake from the station. Without a pause they would never have to stop eating.
function StomachService.bitten(player: Player)
	lastBite[player] = os.clock()
	dirty[player] = true
end

-- Digested calories: to spend, and for the size.
function StomachService.gain(player: Player, data: Types.PlayerData, calories: number)
	data.calories += calories
	data.lifetimeCalories += calories
	GrowthService.update(player, data.lifetimeCalories)
	dirty[player] = true
end

local function sendState(player: Player, data: Types.PlayerData, plot: PlotService.Plot)
	local share = PlotService.eatenShare(plot)
	local capacity = StomachService.capacity(data)
	local state: Types.State = {
		planet = data.planet,
		calories = data.calories,
		lifetimeCalories = data.lifetimeCalories,
		tool = data.tool,
		upgrades = data.upgrades,
		stomachVoxels = Stomach.units(data.stomach) / DigMath.UNITS_PER_VOXEL,
		stomachCapacity = capacity,
		stomachFull = Stomach.free(data.stomach, capacity, Balance.Stomach.MIN_FREE_SHARE) <= 0,
		atStation = atStation[player] == true,
		eatenShare = share,
		done = share >= Balance.Planet.DONE_SHARE and plot.eatenByLayer[#Layers] > 0,
		rain = raining[player] == true,
	}
	Net.get("State"):FireClient(player, state)
end

-- Cake never grows back. If everything in reach is not enough for the next tool, crumbs fall until it is.
local function rescue(player: Player, data: Types.PlayerData, plot: PlotService.Plot, seconds: number)
	local nextTool: any = Economy.tool(Tools, data.planet, data.tool + 1)
	local tool: any = Economy.tool(Tools, data.planet, data.tool)
	local rain = false
	if nextTool and nextTool.price and not plot.busy and data.calories < nextTool.price then
		local missing = Economy.shortfall(
			nextTool.price,
			data.calories,
			data.stomach,
			PlotService.remainingUnits(plot),
			caloriesByLayer,
			tool.maxLayer
		)
		-- Once it started, it goes on until the tool is affordable. The crumbs do not count for the size.
		rain = missing > 0 or raining[player] == true
		if rain then
			data.calories = math.min(nextTool.price, data.calories + nextTool.price * seconds / Balance.Rescue.SECONDS)
			dirty[player] = true
		end
	end
	if rain ~= (raining[player] == true) then
		raining[player] = rain
		dirty[player] = true
	end
end

local function update(player: Player, seconds: number)
	local data = DataService.get(player)
	local plot = PlotService.get(player)
	local character = player.Character
	local root = character and character.PrimaryPart
	if not data or not plot then
		return
	end

	local there = root ~= nil and PlotService.isAtStation(plot, root.Position, GrowthService.scale(player))
	if there ~= (atStation[player] == true) then
		atStation[player] = there
		dirty[player] = true
	end

	local speed = Economy.upgradeValue(Upgrades.digestion, data.upgrades.digestion)
	local paused = os.clock() - (lastBite[player] or -math.huge) < Balance.Stomach.BITE_PAUSE_SECONDS
	if not there or paused then
		speed *= Economy.upgradeValue(Upgrades.auto, data.upgrades.auto)
	end
	local gained = Stomach.digest(data.stomach, speed * seconds, caloriesByLayer)
	if gained > 0 then
		StomachService.gain(player, data, gained)
	end
	rescue(player, data, plot, seconds)

	if dirty[player] then
		dirty[player] = nil
		sendState(player, data, plot)
	end
end

function StomachService.forget(player: Player)
	dirty[player] = nil
	atStation[player] = nil
	raining[player] = nil
	lastBite[player] = nil
end

function StomachService.start()
	task.spawn(function()
		while true do
			local seconds = task.wait(Balance.Stomach.TICK_SECONDS)
			for _, player in Players:GetPlayers() do
				update(player, seconds)
			end
		end
	end)
end

return StomachService
