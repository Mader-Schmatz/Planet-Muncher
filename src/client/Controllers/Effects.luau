--!strict
-- Crumbs, floating numbers, the station sign and the crumb rain. Looks only.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Format = require(Shared.Core.Format)
local Growth = require(Shared.Core.Growth)
local Layers = require(Shared.Config.Layers)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local NUMBER_SECONDS = 0.8
local CRUMBS_PER_BITE = 10
local RAIN_HEIGHT = 30
local RAIN_RATE = 60
local MARK = Locale.get("number.decimal")

local Effects = {}

-- An invisible anchored part that carries effects.
local function anchor(size: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = size
	return part
end

local function crumbs(color: Color3, size: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Enabled = false
	return emitter
end

local function billboard(parent: Instance, text: string, color: Color3, pixels: number): (BillboardGui, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(pixels * 6, pixels)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	gui.Parent = parent
	return gui, label
end

local function onBite(position: Vector3, calories: number, layer: number)
	local state = State.current()
	local scale = if state then Growth.scale(state.lifetimeCalories, Balance.Growth) else 1
	local color = Layers[layer].color
	local part = anchor(Vector3.one)
	part.Position = position
	local emitter = crumbs(Color3.fromRGB(color[1], color[2], color[3]), 0.6 * scale ^ 0.7)
	emitter.Speed = NumberRange.new(6 * scale ^ 0.5, 14 * scale ^ 0.5)
	emitter.SpreadAngle = Vector2.new(50, 50)
	emitter.Acceleration = Vector3.new(0, -40, 0)
	emitter.Parent = part
	part.Parent = Workspace
	emitter:Emit(CRUMBS_PER_BITE)
	if calories >= 1 then
		local gui, label = billboard(part, "+" .. Format.number(calories, MARK), Ui.WHITE, 26)
		local info = TweenInfo.new(NUMBER_SECONDS)
		TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(0, 4 * scale, 0) }):Play()
		TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	Debris:AddItem(part, 1)
end

local function addSign(station: Instance)
	local gui = billboard(station, Locale.get("hud.station"), Ui.YELLOW, 32)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 14, 0)
	gui.MaxDistance = 600
end

function Effects.start()
	Net.get("Bite").OnClientEvent:Connect(onBite)

	for _, station in CollectionService:GetTagged("Station") do
		addSign(station)
	end
	CollectionService:GetInstanceAddedSignal("Station"):Connect(addSign)

	local cloud = anchor(Vector3.new(60, 1, 60))
	local rain = crumbs(Color3.fromRGB(236, 186, 110), 1)
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Speed = NumberRange.new(25, 35)
	rain.Lifetime = NumberRange.new(1.5)
	rain.Rate = RAIN_RATE
	rain.Parent = cloud
	cloud.Parent = Workspace
	State.onChange(function(state)
		rain.Enabled = state.rain
	end)
	RunService.Heartbeat:Connect(function()
		local camera = Workspace.CurrentCamera
		if rain.Enabled and camera then
			cloud.Position = camera.Focus.Position + Vector3.yAxis * RAIN_HEIGHT
		end
	end)
end

return Effects
