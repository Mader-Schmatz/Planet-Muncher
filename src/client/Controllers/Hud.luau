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
	top.Size = UDim2.new(1, -16, 0, 96)
	top.BackgroundTransparency = 1
	top.Parent = gui
	local width = Instance.new("UISizeConstraint")
	width.MaxSize = Vector2.new(560, 96)
	width.Parent = top
	Ui.list(top, Enum.FillDirection.Vertical, 4)

	local numbers = row(top, 1, 22)
	local calories = Ui.label(numbers, UDim2.new(0.5, -3, 1, 0), 16)
	local size = Ui.label(numbers, UDim2.new(0.5, -3, 1, 0), 16)
	local bars = row(top, 2, 22)
	local _, setStomach = Ui.bar(bars, UDim2.new(0.5, -3, 1, 0), Ui.PINK, 14)
	local _, setPlanet = Ui.bar(bars, UDim2.new(0.5, -3, 1, 0), Ui.GREEN, 14)

	local buttons = row(top, 3, Ui.BUTTON_HEIGHT)
	local third = UDim2.new(1 / 3, -4, 1, 0)
	local pulsing: { [string]: TextButton } = {
		shop = Ui.button(buttons, third, Locale.get("hud.shop"), Shop.toggle),
		up = Ui.button(buttons, third, Locale.get("hud.up"), function()
			Net.get("GoUp"):FireServer()
		end),
	}
	Ui.button(buttons, third, Locale.get("hud.view"), Camera.toggle)

	local hint = Ui.label(gui, UDim2.new(1, -16, 0, 34), 16)
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Position = UDim2.new(0.5, 0, 0, 106)
	hint.Visible = false
	local hintWidth = Instance.new("UISizeConstraint")
	hintWidth.MaxSize = Vector2.new(440, 34)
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
		local percent = string.gsub(string.format("%.1f", math.floor(state.eatenShare * 1000) / 10), "%.", MARK)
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
		local glow = (math.sin(os.clock() * PULSE_SPEED) + 1) / 2
		for name, button in pulsing do
			button.BackgroundColor3 = if name == pulse then Ui.PINK:Lerp(Ui.YELLOW, glow) else Ui.PINK
		end
	end)

	Net.get("Report").OnClientEvent:Connect(function(kind: string, values: { any })
		if kind == "blocked" or kind == "tooFar" or kind == "stomachFull" or kind == "loadFailed" then
			flash(Locale.get("hud." .. kind))
			if kind == "loadFailed" then
				hintUntil = math.huge -- stays, nothing else can happen
			end
		elseif kind == "bought" then
			flash(Locale.get("hud.bought", Locale.get(values[1])))
		end
	end)

	Shop.start(gui)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

return Hud
