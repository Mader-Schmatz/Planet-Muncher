--!strict
-- Puts the current tool into the character's hand. Looks only, digging never uses these parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Core.Economy)
local ToolLooks = require(Shared.Config.ToolLooks)
local Tools = require(Shared.Config.Tools)
local DataService = require(script.Parent.DataService)

local MODEL_NAME = "CakeTool"

local ToolModelService = {}

function ToolModelService.update(player: Player)
	local data = DataService.get(player)
	local character = player.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if not data or not character or not hand or not hand:IsA("BasePart") then
		return
	end
	local old = character:FindFirstChild(MODEL_NAME)
	if old then
		old:Destroy()
	end
	local tool: Tools.Tool? = Economy.tool(Tools, data.planet, data.tool)
	local pieces = tool and ToolLooks[tool.id]
	if not pieces then
		return
	end

	-- Later size changes scale these parts together with the character.
	local scale = character:GetScale()
	local folder = Instance.new("Folder")
	folder.Name = MODEL_NAME
	for _, piece in pieces do
		local part = Instance.new("Part")
		part.Shape = (Enum.PartType :: any)[piece.shape]
		part.Size = Vector3.new(piece.size[1], piece.size[2], piece.size[3]) * scale
		part.CFrame = hand.CFrame * CFrame.new(Vector3.new(piece.at[1], piece.at[2], piece.at[3]) * scale)
		part.Color = Color3.fromRGB(piece.color[1], piece.color[2], piece.color[3])
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = part
		weld.Parent = part
		part.Parent = folder
	end
	folder.Parent = character
end

return ToolModelService
