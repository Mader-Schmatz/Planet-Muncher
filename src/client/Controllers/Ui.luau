--!strict
-- Shared look of all interface elements.

local Ui = {}

Ui.PINK = Color3.fromRGB(232, 74, 128)
Ui.DARK = Color3.fromRGB(52, 28, 44)
Ui.GREY = Color3.fromRGB(120, 100, 114)
Ui.GREEN = Color3.fromRGB(54, 168, 92)
Ui.YELLOW = Color3.fromRGB(255, 196, 64)
Ui.WHITE = Color3.new(1, 1, 1)
Ui.BUTTON_HEIGHT = 44 -- comfortable touch target

function Ui.round(item: GuiObject, radius: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 8)
	corner.Parent = item
end

-- Shrinks long texts instead of cutting them.
local function fitText(item: TextLabel | TextButton, maxSize: number)
	item.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = item
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.PaddingTop = UDim.new(0, 2)
	padding.PaddingBottom = UDim.new(0, 2)
	padding.Parent = item
end

function Ui.label(parent: Instance, size: UDim2, textSize: number): TextLabel
	local item = Instance.new("TextLabel")
	item.Size = size
	item.BackgroundColor3 = Ui.DARK
	item.BackgroundTransparency = 0.25
	item.BorderSizePixel = 0
	item.TextColor3 = Ui.WHITE
	item.Font = Enum.Font.GothamBold
	item.Text = ""
	fitText(item, textSize)
	Ui.round(item)
	item.Parent = parent
	return item
end

function Ui.button(parent: Instance, size: UDim2, text: string, onPress: () -> ()): TextButton
	local item = Instance.new("TextButton")
	item.Size = size
	item.BackgroundColor3 = Ui.PINK
	item.BorderSizePixel = 0
	item.TextColor3 = Ui.WHITE
	item.Font = Enum.Font.GothamBold
	item.Text = text
	fitText(item, 16)
	Ui.round(item)
	item.Activated:Connect(onPress)
	item.Parent = parent
	return item
end

-- A label with a bar behind its text. The returned function sets the share and the text.
function Ui.bar(parent: Instance, size: UDim2, color: Color3, textSize: number): (TextLabel, (number, string) -> ())
	local back = Instance.new("Frame")
	back.Size = size
	back.BackgroundColor3 = Ui.DARK
	back.BackgroundTransparency = 0.25
	back.BorderSizePixel = 0
	back.Parent = parent
	Ui.round(back)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	Ui.round(fill)
	local text = Ui.label(back, UDim2.fromScale(1, 1), textSize)
	text.BackgroundTransparency = 1
	return text,
		function(share: number, value: string)
			fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
			text.Text = value
		end
end

function Ui.list(parent: Instance, direction: Enum.FillDirection, padding: number)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.Padding = UDim.new(0, padding)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = parent
end

return Ui
