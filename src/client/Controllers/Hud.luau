--!strict
-- The display for phones: calories, size, stomach, planet, buttons and one hint. No game logic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Economy = require(Shared.Core.Economy)
local Format = require(Shared.Core.Format)
local Growth = require(Shared.Core.Growth)
local Locale = require(Shared.Locale)
local Net = require(Shared.Net)
local Tools = require(Shared.Config.Tools)
local Tutorial = require(Shared.Core.Tutorial)
local Types = require(Shared.Types)
local Upgrades = require(Shared.Config.Upgrades)
local Camera = require(script.Parent.Camera)
local Shop = require(script.Parent.Shop)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local HINT_SECONDS = 1.5
local PULSE_SPEED = 6
local GAP = 4
local INFO_HEIGHT = 22
local HINT_HEIGHT = 34
local MARK = Locale.get("number.decimal")

local Hud = {}

local function row(parent: Instance, order: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 0, height)
	frame.BackgroundTransparency = 1
	frame.LayoutOrder = order
	frame.Parent = parent
	Ui.list(frame, Enum.FillDirection.Horizontal, 6)
	return frame
end

local function tutorialInput(state: Types.State): Tutorial.Input
	local upgrades, cheapest = 0, nil :: number?
	for id, level in state.upgrades :: any do
		upgrades += level
		local price = Economy.upgradePrice((Upgrades :: any)[id], level)
		if price and (not cheapest or price < cheapest) then
			cheapest = price
		end
	end
	local nextTool: Tools.Tool? = Economy.tool(Tools, state.planet, state.tool + 1)
	return {
		lifetimeCalories = state.lifetimeCalories,
		calories = state.calories,
		tool = state.tool,
		stomachShare = state.stomachVoxels / state.stomachCapacity,
		full = state.stomachFull,
		atStation = state.atStation,
		upgrades = upgrades,
		upgradePrice = cheapest,
		toolPrice = if nextTool then nextTool.price else nil,
	}
end

function Hud.start(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- windows never cover their own buttons

	-- Everything sits at the top: the lower corners belong to the thumbstick and the jump button.
	local top = Instance.new("Frame")
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 4)
	top.Size = UDim2.new(1, -16, 0, 0)
	top.BackgroundTransparency = 1
	top.Parent = gui
	local width = Instance.new("UISizeConstraint")
	width.MaxSize = Vector2.new(720, math.huge)
	width.Parent = top
	Ui.list(top, Enum.FillDirection.Vertical, GAP)

	local info = Instance.new("Frame")
	info.BackgroundTransparency = 1
	info.LayoutOrder = 1
	info.Parent = top
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(GAP, GAP)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = info
	local cell = UDim2.fromScale(0.5, 1) -- the grid sets the real size
	local calories = Ui.label(info, cell, 16)
	local size = Ui.label(info, cell, 16)
	local _, setStomach = Ui.bar(info, cell, Ui.PINK, 14)
	local _, setPlanet = Ui.bar(info, cell, Ui.GREEN, 14)
	for index, item in info:GetChildren() do
		if item:IsA("GuiObject") then
			item.LayoutOrder = index
		end
	end

	local buttons = row(top, 2, Ui.BUTTON_HEIGHT)
	local third = UDim2.new(1 / 3, -4, 1, 0)
	local pulsing: { [string]: TextButton } = {
		shop = Ui.button(buttons, third, Locale.get("hud.shop"), Shop.toggle),
		up = Ui.button(buttons, third, Locale.get("hud.up"), function()
			Net.get("GoUp"):FireServer()
		end),
	}
	Ui.button(buttons, third, Locale.get("hud.view"), Camera.toggle)

	local hint = Ui.label(gui, UDim2.new(1, -16, 0, HINT_HEIGHT), 16)
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Visible = false
	local hintWidth = Instance.new("UISizeConstraint")
	hintWidth.MaxSize = Vector2.new(440, HINT_HEIGHT)
	hintWidth.Parent = hint

	local lasting: string? = nil -- tutorial or rain, shown while nothing more urgent happens
	local pulse: string? = nil
	local hintUntil = 0
	local function showLasting()
		hint.Visible = lasting ~= nil
		hint.Text = lasting or ""
	end
	local function flash(text: string)
		hint.Text = text
		hint.Visible = true
		hintUntil = os.clock() + HINT_SECONDS
		task.delay(HINT_SECONDS, function()
			if os.clock() >= hintUntil then
				showLasting()
			end
		end)
	end

	State.onChange(function(state)
		calories.Text = Locale.get("hud.calories", Format.number(state.calories, MARK))
		size.Text =
			Locale.get("hud.size", Format.size(Growth.displayMetres(state.lifetimeCalories, Balance.Growth), MARK))
		local share = state.stomachVoxels / state.stomachCapacity
		setStomach(
			share,
			if state.stomachFull then Locale.get("hud.stomachFull") else Locale.get("hud.stomach", share * 100 // 1)
		)
		-- Two decimals at first, otherwise the early bites would seem to change nothing.
		local value = state.eatenShare * 100
		local digits = if value < 10 then 2 else 1
		value = math.floor(value * 10 ^ digits) / 10 ^ digits
		local percent = string.gsub(string.format(`%.{digits}f`, value), "%.", MARK)
		setPlanet(state.eatenShare / Balance.Planet.DONE_SHARE, Locale.get("hud.planet", percent))

		local key, button = Tutorial.step(tutorialInput(state))
		if state.rain then
			lasting = Locale.get("hud.rain")
		elseif key then
			lasting = Locale.get(key)
		elseif state.stomachFull and not state.atStation then
			lasting, button = Locale.get("tutorial.full"), "up"
		elseif state.done then
			lasting = Locale.get("hud.planetDone")
		else
			lasting = nil
		end
		pulse = button
		if os.clock() >= hintUntil then
			showLasting()
		end
	end)

	RunService.RenderStepped:Connect(function()
		hint.TextTransparency = if Shop.isOpen() then 1 else 0
		hint.BackgroundTransparency = if Shop.isOpen() then 1 else 0.25
		local glow = (math.sin(os.clock() * PULSE_SPEED) + 1) / 2
		for name, button in pulsing do
			button.BackgroundColor3 = if name == pulse then Ui.PINK:Lerp(Ui.YELLOW, glow) else Ui.PINK
		end
	end)

	Net.get("Report").OnClientEvent:Connect(function(kind: string, values: { any })
		if kind == "stomachFull" then
			flash(Locale.get("tutorial.full")) -- says what to do, not only what is wrong
		elseif kind == "blocked" or kind == "tooFar" or kind == "loadFailed" then
			flash(Locale.get("hud." .. kind))
			if kind == "loadFailed" then
				hintUntil = math.huge -- stays, nothing else can happen
			end
		elseif kind == "bought" then
			flash(Locale.get("hud.bought", Locale.get(values[1])))
		end
	end)

	Shop.start(gui)

	-- Held sideways, a phone has little height: everything goes into one line then.
	local function arrange()
		local screen = gui.AbsoluteSize
		local wide = screen.X > screen.Y
		local columns, rows = if wide then 4 else 2, if wide then 1 else 2
		local infoHeight = rows * INFO_HEIGHT + (rows - 1) * GAP
		grid.CellSize = UDim2.new(1 / columns, -GAP * (columns - 1) / columns, 0, INFO_HEIGHT)
		info.Size = UDim2.new(1, 0, 0, infoHeight)
		local height = infoHeight + GAP + Ui.BUTTON_HEIGHT
		top.Size = UDim2.new(1, -16, 0, height)
		hint.Position = UDim2.new(0.5, 0, 0, height + 10)
		Shop.place(height + 10)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	arrange()
	return gui
end

return Hud
