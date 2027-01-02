--!strict
-- Server start: connects players, remotes and services.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Net = require(Shared.Net)
local DataService = require(script.Services.DataService)
local DigService = require(script.Services.DigService)
local GrowthService = require(script.Services.GrowthService)
local PlotService = require(script.Services.PlotService)
local ShopService = require(script.Services.ShopService)
local SpikeService = require(script.Services.SpikeService)
local StomachService = require(script.Services.StomachService)
local ToolModelService = require(script.Services.ToolModelService)

Players.CharacterAutoLoads = false

local lastCall: { [Player]: { [string]: number } } = {}

-- Connects a remote with a cooldown per player. Extra arguments are dropped, each handler checks its types.
local function listen(name: string, cooldown: number, handler: (Player, unknown) -> ())
	Net.get(name).OnServerEvent:Connect(function(player, argument)
		local calls = lastCall[player]
		local now = os.clock()
		if not calls or now - (calls[name] or 0) < cooldown then
			return
		end
		calls[name] = now
		handler(player, argument)
	end)
end

local function spawnCharacter(player: Player)
	if player.Parent == Players then
		player:LoadCharacterAsync()
		-- Only now has the engine finished placing the character on the spawn.
		PlotService.goUp(player)
	end
end

local function onPlayer(player: Player)
	lastCall[player] = {}
	local plot = PlotService.assign(player)
	if not plot then
		player:Kick()
		return
	end
	plot.busy = true

	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		character:WaitForChild("HumanoidRootPart")
		if not character:IsDescendantOf(workspace) then
			character.AncestryChanged:Wait()
		end
		GrowthService.onCharacter(player)
		ToolModelService.update(player)
		humanoid.Died:Once(function()
			task.wait(Players.RespawnTime)
			spawnCharacter(player)
		end)
	end)

	local ready = false
	local data = DataService.load(player, function(saved)
		-- Until the holes are back in the cake, the stored ones stay untouched.
		if ready then
			saved.holes = PlotService.serialize(plot)
		end
	end)
	local started = os.clock()
	local ok, chunks = false, 0
	if data then
		ok, chunks = pcall(PlotService.restore, plot, data.holes)
	end
	ready = ok
	plot.busy = false
	if not ok then
		if data then
			warn("could not restore holes", chunks)
		end
		if player.Parent == Players then
			Net.get("Report"):FireClient(player, "loadFailed", {})
		end
		return
	end

	GrowthService.restore(player, (data :: any).lifetimeCalories)
	-- The character only appears once the ground is complete.
	spawnCharacter(player)
	StomachService.changed(player)
	if SpikeService.isDeveloper(player) then
		Net.get("Report"):FireClient(player, "developer", {})
	end
	Net.get("Report"):FireClient(player, "storage", { DataService.isPersistent() })
	Net.get("Report"):FireClient(player, "result.loaded", { chunks, os.clock() - started })
end

local function onLeave(player: Player)
	lastCall[player] = nil
	DataService.release(player) -- saves the holes before the plot is given away
	GrowthService.forget(player)
	StomachService.forget(player)
	DigService.forget(player)
	PlotService.release(player)
end

listen("Dig", 0, DigService.dig) -- the tool has its own cooldown
listen("GoUp", Balance.Remote.CONTROL_COOLDOWN, PlotService.goUp :: any)
listen("BuyTool", Balance.Remote.CONTROL_COOLDOWN, ShopService.buyTool :: any)
listen("BuyUpgrade", Balance.Remote.CONTROL_COOLDOWN, ShopService.buyUpgrade)
listen("RunTest", Balance.Remote.TEST_COOLDOWN, SpikeService.run)

GrowthService.start()
StomachService.start()
SpikeService.start(function()
	return Players:GetPlayers()
end)

Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(onLeave)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
