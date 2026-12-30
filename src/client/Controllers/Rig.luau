--!strict
-- Keeps the feet of large characters on the ground.
-- The engine scales the hip movement of animations twice after Model:ScaleTo, so at size 16 the legs would sink
-- 20 studs into the cake. Animations are evaluated on every client, so each one corrects all visible characters.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local HIP_JOINT = "Root"

local Rig = {}

local joints: { [Model]: any } = setmetatable({}, { __mode = "k" }) :: any

local function hipJoint(character: Model): any
	local joint = joints[character]
	if not joint or not joint:IsDescendantOf(character) then
		joint = character:FindFirstChild(HIP_JOINT, true)
		if joint and not joint:IsA("AnimationConstraint") and not joint:IsA("Motor6D") then
			joint = nil
		end
		joints[character] = joint
	end
	return joint
end

function Rig.start()
	RunService.PreSimulation:Connect(function()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local scale = if character then character:GetScale() else 1
			if not character or scale == 1 then
				continue
			end
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
			local joint = hipJoint(character)
			-- A throttled animation keeps last frame's transform, which is already corrected.
			if joint and animator and not (animator :: any).EvaluationThrottled then
				local transform: CFrame = joint.Transform
				joint.Transform = transform.Rotation + transform.Position / scale
			end
		end
	end)
end

return Rig
