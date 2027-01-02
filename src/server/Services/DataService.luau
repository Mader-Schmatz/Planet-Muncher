--!strict
-- The only access to saved player data. Holes and progress live in one profile and are saved together.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Migrations = require(Shared.Core.Migrations)
local Types = require(Shared.Types)
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)

local DataService = {}

type PlayerData = Types.PlayerData

local TEMPLATE: PlayerData = {
	version = Balance.Data.VERSION,
	holes = "",
	planet = "cakeEarth",
	calories = 0,
	lifetimeCalories = 0,
	tool = 1,
	upgrades = { stomach = 0, digestion = 0, auto = 0 },
	stomach = { 0, 0, 0, 0, 0 },
}

local store = ProfileStore.New(Balance.Data.STORE_NAME, TEMPLATE)
local profiles: { [Player]: any } = {}

-- Yields. `collect` writes the current state into the data right before every save, including the last one.
-- ProfileStore fires OnSave synchronously, so holes and progress always come from the same moment.
function DataService.load(player: Player, collect: (PlayerData) -> ()): PlayerData?
	local profile = store:StartSessionAsync(tostring(player.UserId), {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		return nil
	end
	profile:AddUserId(player.UserId)
	local ok, problem = pcall(Migrations.run, profile.Data, Balance.Data.VERSION)
	if not ok then
		warn("could not migrate the save", problem)
		profile:EndSession()
		return nil
	end
	profile:Reconcile()
	if player.Parent ~= Players then
		profile:EndSession()
		return nil
	end
	profile.OnSave:Connect(function()
		collect(profile.Data)
	end)
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick()
		end
	end)
	profiles[player] = profile
	return profile.Data
end

-- The live data of a player, nil while loading and once the session has ended.
function DataService.get(player: Player): PlayerData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

function DataService.release(player: Player)
	local profile = profiles[player]
	if profile then
		profiles[player] = nil -- nothing may change after the final save
		profile:EndSession()
	end
end

function DataService.isPersistent(): boolean
	return ProfileStore.DataStoreState == "Access"
end

return DataService
