--!strict
-- Handles dig requests. The client only names a point it wants to dig towards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local DigMath = require(Shared.Core.DigMath)
local Growth = require(Shared.Core.Growth)
local Net = require(Shared.Net)
local Tools = require(Shared.Config.Tools)
local GrowthService = require(script.Parent.GrowthService)
local PlotService = require(script.Parent.PlotService)

local DigService = {}

export type LastBite = { milliseconds: number, voxels: number }

local toolIndex: { [Player]: number } = {}
local lastDig: { [Player]: number } = {}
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

function DigService.selectTool(player: Player, index: unknown)
	if Net.isNumber(index) and Tools[index :: number] then
		toolIndex[player] = index :: number
	end
end

function DigService.lastBite(player: Player): LastBite?
	return lastBite[player]
end

function DigService.dig(player: Player, target: unknown)
	if not Net.isVector3(target) then
		return
	end
	local plot = PlotService.get(player)
	local character = player.Character
	local root = character and character.PrimaryPart
	if not plot or plot.busy or not root then
		return
	end

	local tool = Tools[toolIndex[player] or 1]
	local now = os.clock()
	if now - (lastDig[player] or 0) < tool.cooldown then
		return
	end

	local offset = target :: Vector3 - root.Position
	if offset.Magnitude < 1e-3 then
		return
	end
	local direction = offset.Unit
	local reach = Growth.stats(GrowthService.scale(player), Balance.Growth).reach * Balance.Dig.REACH_TOLERANCE
	local hit = Workspace:Raycast(root.Position, direction * reach, rayParams)
	lastDig[player] = now
	if not hit then
		Net.get("Report"):FireClient(player, "tooFar", {})
		return
	end

	-- The ray hits the drawn surface, the cake itself starts a little deeper.
	local surface = hit.Position - hit.Normal * Balance.Plot.SURFACE_OFFSET
	local position = surface + direction * tool.half[3] * Balance.Dig.PENETRATION - plot.origin
	local started = os.clock()
	local result = PlotService.bite(plot, DigService.newBite(tool, position, direction), tool.maxLayer)
	lastBite[player] = {
		milliseconds = (os.clock() - started) * 1000,
		voxels = result.removedUnits / DigMath.UNITS_PER_VOXEL,
	}
	if result.blocked then
		Net.get("Report"):FireClient(player, "blocked", {})
	end
end

function DigService.forget(player: Player)
	toolIndex[player] = nil
	lastDig[player] = nil
	lastBite[player] = nil
end

return DigService
