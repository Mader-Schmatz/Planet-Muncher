--!strict
-- The shop window: next tool and upgrades. Prices are only shown here, the server decides.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Core.Economy)
local Format = require(Shared.Core.Format)
local Layers = require(Shared.Config.Layers)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Tools = require(Shared.Config.Tools)
local Types = require(Shared.Types)
local Upgrades = require(Shared.Config.Upgrades)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local UPGRADE_ORDER = { "stomach", "digestion", "auto" }
local ROW_HEIGHT = 50
local MARK = Locale.get("number.decimal")

local Shop = {}

local window: Frame

type Row = { title: TextLabel, info: TextLabel, buy: TextButton }

local function addRow(parent: Instance, order: number, onBuy: () -> ()): Row
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, -8, 0, ROW_HEIGHT)
	frame.BackgroundColor3 = Ui.DARK
	frame.BackgroundTransparency = 0.2
	frame.BorderSizePixel = 0
	frame.LayoutOrder = order
	frame.Parent = parent
	Ui.round(frame)
	local title = Ui.label(frame, UDim2.new(1, -124, 0.5, 0), 16)
	title.BackgroundTransparency = 1
	title.TextXAlignment = Enum.TextXAlignment.Left
	local info = Ui.label(frame, UDim2.new(1, -124, 0.5, 0), 13)
	info.Position = UDim2.fromScale(0, 0.5)
	info.BackgroundTransparency = 1
	info.Font = Enum.Font.GothamMedium
	info.TextXAlignment = Enum.TextXAlignment.Left
	local buy = Ui.button(frame, UDim2.fromOffset(110, Ui.BUTTON_HEIGHT), "", onBuy)
	buy.AnchorPoint = Vector2.new(1, 0.5)
	buy.Position = UDim2.new(1, -6, 0.5, 0)
	return { title = title, info = info, buy = buy }
end

local function showPrice(button: TextButton, price: number?, calories: number)
	button.Text = if price then Format.number(price, MARK) else Locale.get("shop.max")
	button.BackgroundColor3 = if price and calories >= price then Ui.GREEN else Ui.GREY
end

-- Small values need a decimal, large ones get short.
local function amount(value: number): string
	if value < 100 then
		return (string.gsub(string.format("%.1f", value), "%.", MARK))
	end
	return Format.number(value, MARK)
end

-- Upgrade effect as shown to the player. Digesting on the go depends on the digestion speed.
local function effect(id: string, level: number, state: Types.State): string
	local value = Economy.upgradeValue((Upgrades :: any)[id], level)
	if id == "auto" then
		value *= Economy.upgradeValue(Upgrades.digestion, state.upgrades.digestion)
	end
	return amount(value)
end

-- Places the window below the display, whose height depends on the orientation.
function Shop.place(top: number)
	window.Position = UDim2.new(0.5, 0, 0, top)
	window.Size = UDim2.new(1, -16, 1, -top - 8)
end

function Shop.isOpen(): boolean
	return window.Visible
end

function Shop.toggle()
	window.Visible = not window.Visible
end

function Shop.start(gui: ScreenGui)
	window = Instance.new("Frame")
	window.Name = "Shop"
	window.AnchorPoint = Vector2.new(0.5, 0)
	window.BackgroundColor3 = Ui.PINK
	window.BackgroundTransparency = 0.1
	window.BorderSizePixel = 0
	window.Active = true -- taps do not dig through the window
	window.ZIndex = 5
	window.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(460, 280)
	limit.Parent = window
	Ui.round(window, 12)

	local title = Ui.label(window, UDim2.new(1, -60, 0, 34), 20)
	title.BackgroundTransparency = 1
	title.Text = Locale.get("shop.title")
	local close = Ui.button(window, UDim2.fromOffset(44, 34), "X", Shop.toggle)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -2, 0, 2)
	close.BackgroundColor3 = Ui.DARK

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(4, 38)
	list.Size = UDim2.new(1, -8, 1, -44)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = window
	Ui.list(list, Enum.FillDirection.Vertical, 6)

	local toolRow = addRow(list, 1, function()
		Net.get("BuyTool"):FireServer()
	end)
	local rows: { [string]: Row } = {}
	for index, id in UPGRADE_ORDER do
		rows[id] = addRow(list, index + 1, function()
			Net.get("BuyUpgrade"):FireServer(id)
		end)
	end

	State.onChange(function(state)
		local tool: Tools.Tool? = Economy.tool(Tools, state.planet, state.tool + 1)
		if tool and tool.price then
			toolRow.title.Text = Locale.get("shop.tool", Locale.get("tool." .. tool.id))
			toolRow.info.Text = Locale.get("shop.toolInfo", Locale.get("layer." .. Layers[tool.maxLayer].id))
			showPrice(toolRow.buy, tool.price, state.calories)
		else
			toolRow.title.Text = Locale.get("shop.toolsDone")
			toolRow.info.Text = ""
			showPrice(toolRow.buy, nil, 0)
		end
		for id, row in rows do
			local upgrade: Economy.Upgrade = (Upgrades :: any)[id]
			local level: number = (state.upgrades :: any)[id]
			row.title.Text = Locale.get("shop.level", Locale.get("upgrade." .. id), level, upgrade.levels)
			row.info.Text = Locale.get(
				"upgrade." .. id .. ".info",
				effect(id, level, state),
				effect(id, math.min(level + 1, upgrade.levels), state)
			)
			showPrice(row.buy, Economy.upgradePrice(upgrade, level), state.calories)
		end
	end)
	window.Parent = gui
end

return Shop
