--!strict
-- Handles dig requests. The client only names a point it wants to dig towards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local DigMath = require(Shared.Core.DigMath)
local Economy = require(Shared.Core.Economy)
local Growth = require(Shared.Core.Growth)
local Layers = require(Shared.Config.Layers)
local Net = require(Shared.Net)
local Stomach = require(Shared.Core.Stomach)
local Tools = require(Shared.Config.Tools)
local DataService = require(script.Parent.DataService)
local GrowthService = require(script.Parent.GrowthService)
local PlotService = require(script.Parent.PlotService)
local StomachService = require(script.Parent.StomachService)

local DigService = {}

export type LastBite = { milliseconds: number, voxels: number }

local nextDig: { [Player]: number } = {}
local lastBite: { [Player]: LastBite } = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { Workspace.Terrain }

function DigService.newBite(tool: Tools.Tool, position: Vector3, direction: Vector3): DigMath.Bite
	return DigMath.newBite(
		tool.shape,
		tool.half[1],
		tool.half[2],
		tool.half[3],
		position.X,
		position.Y,
		position.Z,
		direction.X,
		direction.Y,
		direction.Z
	)
end

function DigService.lastBite(player: Player): LastBite?
	return lastBite[player]
end

function DigService.dig(player: Player, target: unknown)
	if not Net.isVector3(target) then
		return
	end
	local data = DataService.get(player)
	local plot = PlotService.get(player)
	local character = player.Character
	local root = character and character.PrimaryPart
	if not data or not plot or plot.busy or not root then
		return
	end

	local tool: Tools.Tool = assert(Economy.tool(Tools, data.planet, data.tool), "unknown tool")
	local scale = GrowthService.scale(player)
	local now = os.clock()
	local allowed = nextDig[player] or 0
	if now < allowed - Balance.Dig.COOLDOWN_TOLERANCE then
		return
	end

	local offset = target :: Vector3 - root.Position
	if offset.Magnitude < 1e-3 then
		return
	end
	local direction = offset.Unit
	local reach = Growth.stats(scale, Balance.Growth).reach * Balance.Dig.REACH_TOLERANCE
	local hit = Workspace:Raycast(root.Position, direction * reach, rayParams)
	nextDig[player] = math.max(allowed, now - Balance.Dig.COOLDOWN_TOLERANCE)
		+ Growth.biteSeconds(tool.cooldown, scale, Balance.Growth)
	if not hit then
		Net.get("Report"):FireClient(player, "tooFar", {})
		return
	end

	local free = Stomach.free(data.stomach, StomachService.capacity(data), Balance.Stomach.MIN_FREE_SHARE)
	if free <= 0 then
		Net.get("Report"):FireClient(player, "stomachFull", {})
		return
	end

	-- The ray hits the drawn surface, the cake itself starts a little deeper.
	local surface = hit.Position - hit.Normal * Balance.Plot.SURFACE_OFFSET
	local position = surface + direction * tool.half[3] * Balance.Dig.PENETRATION - plot.origin
	local started = os.clock()
	local result = PlotService.bite(plot, DigService.newBite(tool, position, direction), tool.maxLayer, free)
	lastBite[player] = {
		milliseconds = (os.clock() - started) * 1000,
		voxels = result.removedUnits / DigMath.UNITS_PER_VOXEL,
	}
	if result.changed then
		Stomach.add(data.stomach, result.removedByLayer)
		StomachService.changed(player)
		local calories, deepest = 0, 1
		for layer, units in result.removedByLayer do
			calories += units / DigMath.UNITS_PER_VOXEL * Layers[layer].calories
			deepest = math.max(deepest, layer)
		end
		Net.get("Bite"):FireClient(player, hit.Position, calories, deepest)
	elseif result.blocked then
		Net.get("Report"):FireClient(player, "blocked", {})
	end
end

function DigService.forget(player: Player)
	nextDig[player] = nil
	lastBite[player] = nil
end

return DigService
