--!strict
-- Switches between the view from behind and the first-person view.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)

-- On a computer the first-person view locks the mouse, so buttons are out of reach and a key is needed.
local TOGGLE_KEY = Enum.KeyCode.V

-- From the station the cake lies towards +Z. Looking down further would move the cake behind the display at the top.
local CAKE_DIRECTION = Vector3.new(0, -0.2, 1).Unit
local ZOOM_SHARE = 0.8 -- of the largest distance, after leaving the first-person view
local ZOOM_SECONDS = 0.3
local SUBJECT_SECONDS = 3 -- how long a new character may take to become the camera subject

local Camera = {}

-- Turns the camera once, after that the player controls it as usual.
local function faceCake()
	local character = Players.LocalPlayer.Character
	local started = os.clock()
	while os.clock() - started < SUBJECT_SECONDS do
		local camera = Workspace.CurrentCamera
		local subject = camera and camera.CameraSubject
		if camera and subject and character and subject:IsDescendantOf(character) then
			RunService.RenderStepped:Wait()
			local focus = camera.Focus.Position
			local distance = (camera.CFrame.Position - focus).Magnitude
			-- The follow camera on phones restores its last direction unless the type changes in between.
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = CFrame.lookAlong(focus - CAKE_DIRECTION * distance, CAKE_DIRECTION)
			camera.CameraType = Enum.CameraType.Custom
			return
		end
		RunService.RenderStepped:Wait()
		character = Players.LocalPlayer.Character
	end
end

function Camera.toggle()
	local player = Players.LocalPlayer
	if player.CameraMode == Enum.CameraMode.Classic then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		return
	end
	player.CameraMode = Enum.CameraMode.Classic
	-- The camera would stay right behind the head. A short-lived minimum moves it back to a useful distance.
	local nearest = player.CameraMinZoomDistance
	local wanted = math.max(nearest, player.CameraMaxZoomDistance * ZOOM_SHARE)
	player.CameraMinZoomDistance = wanted
	local applied = player.CameraMinZoomDistance -- the engine rounds it
	task.wait(ZOOM_SECONDS)
	if player.CameraMinZoomDistance == applied then -- unless the server set a new one meanwhile
		player.CameraMinZoomDistance = nearest
	end
end

function Camera.start()
	Net.get("Report").OnClientEvent:Connect(function(kind: string)
		if kind == "placed" then
			faceCake()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == TOGGLE_KEY and not processed then
			Camera.toggle()
		end
	end)
end

return Camera
