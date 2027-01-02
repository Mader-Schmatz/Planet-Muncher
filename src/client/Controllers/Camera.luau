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

-- From the station the cake lies towards +Z. Looking slightly down shows the place to dig.
local CAKE_DIRECTION = Vector3.new(0, -0.45, 1).Unit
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
	player.CameraMode = if player.CameraMode == Enum.CameraMode.LockFirstPerson
		then Enum.CameraMode.Classic
		else Enum.CameraMode.LockFirstPerson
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
