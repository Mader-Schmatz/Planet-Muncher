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
local CRUMBS_PER_BITE = 6
local CRUMB_SIZE = 0.5
local CRUMB_SPEED = 22
local CRUMB_SECONDS = 0.7
local CRUMB_SHADE = 0.78
local RAIN_RATE = 20 -- crumbs per second
local RAIN_RADIUS = 14
local RAIN_SECONDS = 1.5
local MARK = Locale.get("number.decimal")

local random = Random.new()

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

-- Small cubes, a bit darker than the cake so they stand out from it.
local function crumb(position: Vector3, velocity: Vector3, color: { number }, size: number, seconds: number)
	local part = anchor(Vector3.one * size)
	part.Anchored = false
	part.Transparency = 0
	part.Massless = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = Color3.fromRGB(color[1] * CRUMB_SHADE, color[2] * CRUMB_SHADE, color[3] * CRUMB_SHADE)
	part.CFrame = CFrame.new(position) * CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0)
	part.Parent = Workspace
	part.AssemblyLinearVelocity = velocity
	part.AssemblyAngularVelocity = random:NextUnitVector() * 10
	Debris:AddItem(part, seconds)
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
	part.Parent = Workspace
	local speed = CRUMB_SPEED * scale ^ 0.5
	for _ = 1, CRUMBS_PER_BITE do
		local sideways = random:NextUnitVector() * Vector3.new(0.6, 0, 0.6)
		crumb(position, (sideways + Vector3.yAxis) * speed, color, CRUMB_SIZE * scale ^ 0.8, CRUMB_SECONDS)
	end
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

	local nextCrumb = 0
	RunService.Heartbeat:Connect(function()
		local state = State.current()
		local camera = Workspace.CurrentCamera
		local now = os.clock()
		if not state or not state.rain or not camera or now < nextCrumb then
			return
		end
		nextCrumb = now + 1 / RAIN_RATE
		local scale = Growth.scale(state.lifetimeCalories, Balance.Growth)
		local spread = RAIN_RADIUS * scale
		local offset = Vector3.new(random:NextNumber(-spread, spread), spread, random:NextNumber(-spread, spread))
		local layer = Layers[random:NextInteger(1, #Layers)]
		crumb(camera.Focus.Position + offset, Vector3.zero, layer.color, CRUMB_SIZE * 1.5 * scale, RAIN_SECONDS)
	end)
end

return Effects
