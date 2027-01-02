--!strict
-- Latest progress from the server, shared by all controllers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Types = require(Shared.Types)

local State = {}

local latest: Types.State? = nil
local listeners: { (Types.State) -> () } = {}

function State.current(): Types.State?
	return latest
end

function State.onChange(listener: (Types.State) -> ())
	table.insert(listeners, listener)
	if latest then
		listener(latest)
	end
end

function State.start()
	Net.get("State").OnClientEvent:Connect(function(state: Types.State)
		latest = state
		for _, listener in listeners do
			listener(state)
		end
	end)
end

return State
