--!strict
-- Turns taps and held clicks into dig requests. The server decides what they do.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Economy = require(Shared.Core.Economy)
local Growth = require(Shared.Core.Growth)
local Net = require(Shared.Net)
local Tools = require(Shared.Config.Tools)
local State = require(script.Parent.State)

local RAY_LENGTH = 2000
local HOLD_SECONDS = 0.18 -- a touch that stays this long in place starts digging
local HOLD_MOVE_PIXELS = 14 -- a finger that moves further turns the camera instead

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

-- Time between two requests, from the current tool and size.
local function interval(): number
	local state = State.current()
	if not state then
		return math.huge
	end
	local tool: Tools.Tool? = Economy.tool(Tools, state.planet, state.tool)
	local scale = Growth.scale(state.lifetimeCalories, Balance.Growth)
	return if tool then Growth.biteSeconds(tool.cooldown, scale, Balance.Growth) else math.huge
end

function Input.start()
	local mouseHeld = false
	local touch: InputObject? = nil
	local touchStart, touchBegan = Vector3.zero, 0
	local digging = false -- the current touch is held in place and digs

	UserInputService.TouchTapInWorld:Connect(function(position, processed)
		if not processed then
			-- Touch positions leave out the top bar, unlike GetMouseLocation.
			digAt(position + GuiService:GetGuiInset())
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			mouseHeld = true
		elseif input.UserInputType == Enum.UserInputType.Touch and not touch then
			touch, touchStart, touchBegan, digging = input, input.Position, os.clock(), false
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			mouseHeld = false
		elseif input == touch then
			touch = nil
		end
	end)

	local nextDig = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if touch and not digging then
			if (touch.Position - touchStart).Magnitude > HOLD_MOVE_PIXELS then
				touch = nil
			elseif now - touchBegan >= HOLD_SECONDS then
				digging = true
			end
		end
		if now < nextDig or not (mouseHeld or (touch and digging)) then
			return
		end
		nextDig = math.max(nextDig, now - 1 / 30) + interval()
		if touch then
			digAt(Vector2.new(touch.Position.X, touch.Position.Y) + GuiService:GetGuiInset())
		else
			digAt(UserInputService:GetMouseLocation())
		end
	end)
end

return Input
