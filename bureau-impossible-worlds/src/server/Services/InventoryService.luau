--[[
	InventoryService — предметы и ресурсы игрока.
	Продажа ресурсов исследовательнице у стойки Бюро (кнопка "Сдать находки").
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Config.Items)

local InventoryService = {}
local services

InventoryService.MaxStack = 9999

function InventoryService:Init(registry)
	services = registry
end

function InventoryService:Start()
	services.SecurityService:OnEvent("SellAll", { Args = {}, Rate = 1 }, function(player)
		self:SellAll(player)
	end)
end

function InventoryService:Count(player: Player, itemId: string): number
	local d = services.PlayerDataService:Get(player)
	return d and (d.Inventory[itemId] or 0) or 0
end

-- silent = без события сбора (для наград заданий, чтобы не было двойного счёта)
function InventoryService:Add(player: Player, itemId: string, count: number, silent: boolean?): boolean
	local d = services.PlayerDataService:Get(player)
	local def = Items.Get(itemId)
	if not d or not def or count <= 0 then
		return false
	end
	count = math.floor(count)
	d.Inventory[itemId] = math.min(self.MaxStack, (d.Inventory[itemId] or 0) + count)
	services.PlayerDataService:Changed(player, "Inventory")
	if not silent then
		services.QuestService:Record(player, "Collect:" .. itemId, count)
	end
	return true
end

function InventoryService:Remove(player: Player, itemId: string, count: number): boolean
	local d = services.PlayerDataService:Get(player)
	if not d or count <= 0 then
		return false
	end
	local have = d.Inventory[itemId] or 0
	if have < count then
		return false
	end
	local left = have - count
	d.Inventory[itemId] = left > 0 and left or nil
	services.PlayerDataService:Changed(player, "Inventory")
	return true
end

-- Сдаёт все продаваемые ресурсы за Research Coins.
-- Угощения, ключи (руны) и реликвии для заданий не продаются автоматически.
function InventoryService:SellAll(player: Player)
	local d = services.PlayerDataService:Get(player)
	if not d then
		return
	end
	local total = 0
	for itemId, count in d.Inventory do
		local def = Items.Get(itemId)
		if def and def.SellCoins > 0 and def.Category == "Resource" then
			total += def.SellCoins * count
			d.Inventory[itemId] = nil
		end
	end
	if total <= 0 then
		services.SecurityService:Notify(player, "Нечего сдавать — собери ресурсы в экспедиции!", "Info", "📦")
		return
	end
	services.PlayerDataService:Changed(player, "Inventory")
	local bonus = services.EconomyService:CoinMultiplier(player)
	services.EconomyService:Grant(player, { Coins = math.floor(total * bonus) }, "Находки сданы в Бюро")
end

return InventoryService
