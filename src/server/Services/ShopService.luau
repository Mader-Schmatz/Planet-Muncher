--!strict
-- Buys tools and upgrades with calories. The client only names what it wants.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Core.Economy)
local Net = require(Shared.Net)
local Tools = require(Shared.Config.Tools)
local Upgrades = require(Shared.Config.Upgrades)
local DataService = require(script.Parent.DataService)
local StomachService = require(script.Parent.StomachService)
local ToolModelService = require(script.Parent.ToolModelService)

local ShopService = {}

-- Tools come in order, so there is nothing to choose.
function ShopService.buyTool(player: Player)
	local data = DataService.get(player)
	local tool: Tools.Tool? = if data then Economy.tool(Tools, data.planet, data.tool + 1) else nil
	if not data or not tool or not tool.price or data.calories < tool.price then
		return
	end
	data.calories -= tool.price
	data.tool = tool.tier
	ToolModelService.update(player)
	StomachService.changed(player)
	Net.get("Report"):FireClient(player, "bought", { "tool." .. tool.id })
end

function ShopService.buyUpgrade(player: Player, id: unknown)
	local data = DataService.get(player)
	local upgrade: Economy.Upgrade? = if type(id) == "string" then (Upgrades :: any)[id] else nil
	if not data or not upgrade then
		return
	end
	local levels = data.upgrades :: any
	local price = Economy.upgradePrice(upgrade, levels[id])
	if not price or data.calories < price then
		return
	end
	data.calories -= price
	levels[id] += 1
	StomachService.changed(player)
	Net.get("Report"):FireClient(player, "bought", { "upgrade." .. id :: string })
end

return ShopService
