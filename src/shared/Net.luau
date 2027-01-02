--!strict
-- Every remote of the game, plus the argument checks the server applies to them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

local FOLDER_NAME = "Remotes"
local NAMES = {
	"Dig", -- client: target Vector3
	"GoUp", -- client
	"BuyTool", -- client: the next tier
	"BuyUpgrade", -- client: upgrade id
	"RunTest", -- client: test name, only for developers
	"State", -- server: Types.State
	"Bite", -- server: position Vector3, calories, layer index
	"Report", -- server: kind string, values table
}

local folder: Instance
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

function Net.get(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

function Net.isNumber(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

function Net.isVector3(value: unknown): boolean
	return typeof(value) == "Vector3" and Net.isNumber(value.X) and Net.isNumber(value.Y) and Net.isNumber(value.Z)
end

return Net
