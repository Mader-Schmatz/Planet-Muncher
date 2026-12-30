--!strict
-- Turns taps and held clicks into dig requests. The server decides what they do.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)

local RAY_LENGTH = 2000
local REPEAT_SECONDS = 0.1

local Input = {}

local function digAt(screen: Vector2)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, params)
	if hit then
		Net.get("Dig"):FireServer(hit.Position)
	end
end

function Input.start()
	UserInputService.TouchTapInWorld:Connect(function(position, processed)
		if not processed then
			-- Touch positions leave out the top bar, unlike GetMouseLocation.
			local inset = game:GetService("GuiService"):GetGuiInset()
			digAt(position + inset)
		end
	end)

	local held = false
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
			held = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			held = false
		end
	end)

	local last = 0
	RunService.Heartbeat:Connect(function()
		if held and os.clock() - last >= REPEAT_SECONDS then
			last = os.clock()
			digAt(UserInputService:GetMouseLocation())
		end
	end)
end

return Input
