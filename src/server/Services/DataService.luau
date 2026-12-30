--!strict
-- The only access to saved player data. Holes and progress live in one profile and are saved together.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)

local DataService = {}

export type PlayerData = {
	version: number,
	holes: string, -- Base64 of ChunkMask.encode, "" for an untouched cake
}

local TEMPLATE: PlayerData = { version = Balance.Data.VERSION, holes = "" }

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

function DataService.release(player: Player)
	local profile = profiles[player]
	if profile then
		profile:EndSession()
	end
end

function DataService.isPersistent(): boolean
	return ProfileStore.DataStoreState == "Access"
end

return DataService
