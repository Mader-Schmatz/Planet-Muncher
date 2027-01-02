--!strict
-- Scales characters on the server in small steps and keeps speed, jump and camera in line with the size.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Growth = require(Shared.Core.Growth)

local Config = Balance.Growth

local GrowthService = {}

local current: { [Player]: number } = {}
local target: { [Player]: number } = {}

local function standingHeight(humanoid: Humanoid, root: BasePart): number
	return humanoid.HipHeight + root.Size.Y / 2
end

local function applyScale(player: Player, scale: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not character or not humanoid or not root then
		return
	end

	local velocity = root.AssemblyLinearVelocity
	local ratio = scale / character:GetScale()
	local heightBefore = standingHeight(humanoid, root)
	local hipHeight = humanoid.HipHeight * ratio
	character:ScaleTo(scale)
	humanoid.HipHeight = hipHeight
	-- ScaleTo grows around the pivot, so lift the body by the extra leg length to keep the feet on the ground.
	character:PivotTo(character:GetPivot() + Vector3.yAxis * (standingHeight(humanoid, root) - heightBefore))
	root.AssemblyLinearVelocity = velocity
	root.AssemblyAngularVelocity = Vector3.zero

	local stats = Growth.stats(scale, Config)
	humanoid.WalkSpeed = stats.walkSpeed
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = stats.jumpHeight
	-- Order matters: the engine rejects a minimum above the maximum.
	if stats.cameraMax >= player.CameraMinZoomDistance then
		player.CameraMaxZoomDistance = stats.cameraMax
		player.CameraMinZoomDistance = stats.cameraMin
	else
		player.CameraMinZoomDistance = stats.cameraMin
		player.CameraMaxZoomDistance = stats.cameraMax
	end
	current[player] = scale
end

function GrowthService.scale(player: Player): number
	return current[player] or Config.MIN_SCALE
end

-- Called when calories were digested. The character follows in steps.
function GrowthService.update(player: Player, lifetimeCalories: number)
	target[player] = Growth.scale(lifetimeCalories, Config)
end

-- The saved size, without growing through all steps again. Call before the character appears.
function GrowthService.restore(player: Player, lifetimeCalories: number)
	local scale = Growth.scale(lifetimeCalories, Config)
	current[player], target[player] = scale, scale
end

function GrowthService.onCharacter(player: Player)
	applyScale(player, GrowthService.scale(player))
end

function GrowthService.forget(player: Player)
	current[player] = nil
	target[player] = nil
end

function GrowthService.start()
	task.spawn(function()
		while true do
			task.wait(Config.STEP_SECONDS)
			for _, player in Players:GetPlayers() do
				local wanted = target[player]
				local scale = GrowthService.scale(player)
				if wanted and wanted ~= scale then
					applyScale(player, Growth.step(scale, wanted, Config))
				end
			end
		end
	end)
end

return GrowthService
