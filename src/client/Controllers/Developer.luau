--!strict
-- Measurements and shortcuts. Appears only for developers, the server checks that again.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Ui = require(script.Parent.Ui)

local TEST_NAMES = { "grant", "reload", "volume", "biteTime", "sixPlayers", "worstLoad", "biteParts", "reset" }

local Developer = {}

local function build(gui: ScreenGui): (TextLabel, TextLabel, TextLabel, ScrollingFrame)
	local panel = Instance.new("ScrollingFrame")
	panel.Position = UDim2.fromOffset(8, 188)
	panel.Size = UDim2.new(0, 230, 1, -196)
	panel.BackgroundTransparency = 1
	panel.BorderSizePixel = 0
	panel.ScrollBarThickness = 4
	panel.CanvasSize = UDim2.new()
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.Visible = false
	panel.Parent = gui
	Ui.list(panel, Enum.FillDirection.Vertical, 6)

	local toggle = Ui.button(gui, UDim2.fromOffset(60, 36), Locale.get("hud.tests"), function()
		panel.Visible = not panel.Visible
	end)
	toggle.Position = UDim2.fromOffset(8, 146)
	toggle.BackgroundColor3 = Ui.GREY

	local status = Ui.label(panel, UDim2.new(1, 0, 0, 52), 13)
	for index, name in TEST_NAMES do
		local item = Ui.button(panel, UDim2.new(1, 0, 0, Ui.BUTTON_HEIGHT), Locale.get("test." .. name), function()
			Net.get("RunTest"):FireServer(name)
		end)
		item.LayoutOrder = index
	end
	local storage = Ui.label(panel, UDim2.new(1, 0, 0, 36), 13)
	storage.LayoutOrder = #TEST_NAMES + 1
	local results = Ui.label(panel, UDim2.new(1, 0, 0, 160), 13)
	results.LayoutOrder = #TEST_NAMES + 2
	results.TextXAlignment = Enum.TextXAlignment.Left
	results.TextYAlignment = Enum.TextYAlignment.Top
	return status, storage, results, panel
end

function Developer.start(gui: ScreenGui)
	local status: TextLabel, storage: TextLabel, results: TextLabel, panel: ScrollingFrame
	local lines: { string } = {}

	-- Frame rate: average of the last status interval and the lowest one inside the window.
	local frames, since = 0, os.clock()
	local history: { { at: number, rate: number } } = {}
	RunService.RenderStepped:Connect(function()
		frames += 1
	end)

	local function onStatus(values: { any })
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
		status.Text =
			Locale.get("hud.status", math.round(rate), math.round(lowest), values[1], values[2], values[3], values[4])
	end

	Net.get("Report").OnClientEvent:Connect(function(kind: string, values: { any })
		if kind == "developer" and not panel then
			status, storage, results, panel = build(gui)
		elseif not panel then
			return
		elseif kind == "status" then
			onStatus(values)
		elseif kind == "storage" then
			storage.Text = Locale.get(if values[1] then "hud.storage.Access" else "hud.storage.mock")
		elseif kind == "hud.busy" or string.sub(kind, 1, 7) == "result." then
			-- Results may carry text keys such as tool names.
			for index, value in values do
				if type(value) == "string" then
					values[index] = Locale.get(value)
				end
			end
			table.insert(lines, 1, Locale.get(kind, table.unpack(values)))
			lines[6] = nil
			results.Text = table.concat(lines, "\n")
		end
	end)
end

return Developer
