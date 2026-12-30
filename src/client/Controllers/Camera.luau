--!strict
-- Switches between the view from behind and the first-person view.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

-- On a computer the first-person view locks the mouse, so buttons are out of reach and a key is needed.
local TOGGLE_KEY = Enum.KeyCode.V

local Camera = {}

function Camera.toggle()
	local player = Players.LocalPlayer
	player.CameraMode = if player.CameraMode == Enum.CameraMode.LockFirstPerson
		then Enum.CameraMode.Classic
		else Enum.CameraMode.LockFirstPerson
end

function Camera.start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == TOGGLE_KEY and not processed then
			Camera.toggle()
		end
	end)
end

return Camera
