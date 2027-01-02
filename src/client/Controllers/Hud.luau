--!strict
-- Test panel of the spike: status, tool, size slider and measurements. No game logic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Tools = require(Shared.Config.Tools)
local Camera = require(script.Parent.Camera)

local PINK = Color3.fromRGB(232, 74, 128)
local DARK = Color3.fromRGB(52, 28, 44)
local WHITE = Color3.new(1, 1, 1)
local BUTTON_HEIGHT = 44 -- comfortable touch target
local TEST_NAMES = { "reload", "volume", "biteTime", "sixPlayers", "worstLoad", "biteParts", "reset" }
local HINT_SECONDS = 1.5

local Hud = {}

local function label(parent: Instance, size: UDim2, order: number): TextLabel
	local item = Instance.new("TextLabel")
	item.Size = size
	item.LayoutOrder = order
	item.BackgroundColor3 = DARK
	item.BackgroundTransparency = 0.25
	item.TextColor3 = WHITE
	item.Font = Enum.Font.GothamMedium
	item.TextSize = 14
	item.TextWrapped = true
	item.Parent = parent
	Instance.new("UICorner").Parent = item
	return item
end

local function button(parent: Instance, text: string, order: number, onPress: () -> ()): TextButton
	local item = Instance.new("TextButton")
	item.Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT)
	item.LayoutOrder = order
	item.BackgroundColor3 = PINK
	item.TextColor3 = WHITE
	item.Font = Enum.Font.GothamBold
	item.TextSize = 15
	item.TextWrapped = true
	item.Text = text
	item.Parent = parent
	Instance.new("UICorner").Parent = item
	item.Activated:Connect(onPress)
	return item
end

local function addSlider(parent: Instance, order: number)
	local minScale, maxScale = Balance.Growth.MIN_SCALE, Balance.Growth.MAX_SCALE
	local track = label(parent, UDim2.new(1, 0, 0, BUTTON_HEIGHT), order)
	track.Active = true
	track.Text = Locale.get("hud.scale", minScale)
	track.ZIndex = 2
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = PINK
	fill.BackgroundTransparency = 0.3
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	Instance.new("UICorner").Parent = fill

	local dragging: InputObject? = nil
	local function update(input: InputObject)
		local share = math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		local scale = minScale + share * (maxScale - minScale)
		fill.Size = UDim2.fromScale(share, 1)
		track.Text = Locale.get("hud.scale", scale)
		return scale
	end
	track.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = input
			update(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement) then
			update(input)
		end
	end)
	-- Only the final value is sent, the server grows the character in steps.
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
			Net.get("SetScale"):FireServer(update(input))
		end
	end)
end

function Hud.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "SpikeHud"
	gui.ResetOnSpawn = false

	local status = label(gui, UDim2.fromOffset(330, 42), 0)
	status.Position = UDim2.new(0.5, 0, 0, 4)
	status.AnchorPoint = Vector2.new(0.5, 0)
	status.Text = ""

	local hint = label(gui, UDim2.fromOffset(260, 36), 0)
	hint.Position = UDim2.new(0.5, 0, 0, 104) -- right below the button row
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.ZIndex = 3
	hint.Visible = false

	local panel = Instance.new("ScrollingFrame")
	panel.Position = UDim2.new(0, 8, 0, 104)
	panel.Size = UDim2.new(0, 230, 1, -112)
	panel.BackgroundTransparency = 1
	panel.BorderSizePixel = 0
	panel.ScrollBarThickness = 4
	panel.CanvasSize = UDim2.new()
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.Visible = false
	panel.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = panel

	local quick = Instance.new("Frame")
	-- One row at the top: the lower corners belong to the thumbstick and the jump button.
	quick.AnchorPoint = Vector2.new(0.5, 0)
	quick.Position = UDim2.new(0.5, 0, 0, 52)
	quick.Size = UDim2.new(1, -16, 0, BUTTON_HEIGHT)
	quick.BackgroundTransparency = 1
	quick.Parent = gui
	local quickWidth = Instance.new("UISizeConstraint")
	quickWidth.MaxSize = Vector2.new(700, BUTTON_HEIGHT)
	quickWidth.Parent = quick
	local quickLayout = layout:Clone()
	quickLayout.FillDirection = Enum.FillDirection.Horizontal
	quickLayout.Parent = quick

	local tool = 1
	local toolButton: TextButton
	toolButton = button(quick, Locale.get("hud.tool", Locale.get("tool." .. Tools[1].id)), 1, function()
		tool = tool % #Tools + 1
		toolButton.Text = Locale.get("hud.tool", Locale.get("tool." .. Tools[tool].id))
		Net.get("SelectTool"):FireServer(tool)
	end)
	button(quick, Locale.get("hud.up"), 2, function()
		Net.get("GoUp"):FireServer()
	end)
	button(quick, Locale.get("hud.view"), 3, Camera.toggle)
	button(quick, Locale.get("hud.menu"), 4, function()
		panel.Visible = not panel.Visible
	end)
	for _, item in quick:GetChildren() do
		if item:IsA("TextButton") then
			item.Size = UDim2.new(0.25, -5, 1, 0)
			-- Long tool names have to fit on a phone held upright.
			item.TextScaled = true
			local textSize = Instance.new("UITextSizeConstraint")
			textSize.MaxTextSize = 15
			textSize.Parent = item
		end
	end

	addSlider(panel, 1)
	for index, name in TEST_NAMES do
		button(panel, Locale.get("test." .. name), index + 1, function()
			Net.get("RunTest"):FireServer(name)
		end)
	end
	local storage = label(panel, UDim2.new(1, 0, 0, 36), 20)
	storage.Text = ""
	local results = label(panel, UDim2.new(1, 0, 0, 0), 21)
	results.AutomaticSize = Enum.AutomaticSize.Y
	results.TextXAlignment = Enum.TextXAlignment.Left
	results.Text = ""

	-- Frame rate: average of the last status interval and the lowest one inside the window.
	local frames, since = 0, os.clock()
	local history: { { at: number, rate: number } } = {}
	RunService.RenderStepped:Connect(function()
		frames += 1
	end)

	local hintUntil = 0
	Net.get("Report").OnClientEvent:Connect(function(kind: string, values: { any })
		if kind == "status" then
			local now = os.clock()
			local rate = frames / (now - since)
			frames, since = 0, now
			table.insert(history, { at = now, rate = rate })
			while now - history[1].at > Balance.Spike.FPS_WINDOW_SECONDS do
				table.remove(history, 1)
			end
			local lowest = rate
			for _, entry in history do
				lowest = math.min(lowest, entry.rate)
			end
			status.Text = Locale.get(
				"hud.status",
				math.round(rate),
				math.round(lowest),
				values[1],
				values[2],
				values[3],
				values[4]
			)
		elseif kind == "blocked" or kind == "tooFar" then
			hint.Text = Locale.get("hud." .. kind)
			hint.Visible = true
			hintUntil = os.clock() + HINT_SECONDS
			task.delay(HINT_SECONDS, function()
				if os.clock() >= hintUntil then
					hint.Visible = false
				end
			end)
		elseif kind == "storage" then
			storage.Text = Locale.get(if values[1] then "hud.storage.Access" else "hud.storage.mock")
		elseif kind == "loadFailed" then
			hint.Text = Locale.get("hud.loadFailed")
			hint.Visible = true
		else
			-- Results may carry text keys such as tool names.
			for index, value in values do
				if type(value) == "string" then
					values[index] = Locale.get(value)
				end
			end
			results.Text = Locale.get(kind, table.unpack(values)) .. "\n" .. results.Text
			if kind ~= "result.loaded" then
				panel.Visible = true
			end
		end
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Hud
