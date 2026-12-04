--[[
	EconomyService — валюты (Research Coins, Energy Crystals) и выдача наград.
	Только сервер меняет валюту. Награда — таблица:
	  { Coins, Crystals, Xp, Items = { [itemId] = n }, Pet = petId, Cosmetic = itemId }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shop = require(Shared.Config.Shop)

local EconomyService = {}
local services

function EconomyService:Init(registry)
	services = registry
end

function EconomyService:Start() end

local function data(player)
	return services.PlayerDataService:Get(player)
end

function EconomyService:Add(player: Player, currency: string, amount: number): boolean
	local d = data(player)
	if not d or (currency ~= "Coins" and currency ~= "Crystals") then
		return false
	end
	amount = math.floor(amount)
	if amount <= 0 then
		return false
	end
	d[currency] += amount
	services.PlayerDataService:Changed(player, currency)
	services.LeaderboardService:UpdateStats(player)
	return true
end

function EconomyService:CanAfford(player: Player, price): boolean
	local d = data(player)
	if not d then
		return false
	end
	if not price then
		return true
	end
	return d.Coins >= (price.Coins or 0) and d.Crystals >= (price.Crystals or 0)
end

-- Списывает цену целиком или не списывает ничего
function EconomyService:Spend(player: Player, price): boolean
	if not self:CanAfford(player, price) then
		return false
	end
	local d = data(player)
	if price.Coins and price.Coins > 0 then
		d.Coins -= price.Coins
		services.PlayerDataService:Changed(player, "Coins")
	end
	if price.Crystals and price.Crystals > 0 then
		d.Crystals -= price.Crystals
		services.PlayerDataService:Changed(player, "Crystals")
	end
	return true
end

-- Множитель монет от активного питомца (стат Luck)
function EconomyService:CoinMultiplier(player: Player): number
	local luck = services.PetService:ActiveStat(player, "Luck")
	return 1 + luck / 100
end

-- Выдаёт награду. silent = не показывать уведомление
function EconomyService:Grant(player: Player, reward, reason: string?, silent: boolean?)
	if not reward or not data(player) then
		return
	end
	local parts = {}
	if reward.Coins and reward.Coins > 0 then
		self:Add(player, "Coins", reward.Coins)
		table.insert(parts, "+" .. reward.Coins .. " 🪙")
	end
	if reward.Crystals and reward.Crystals > 0 then
		self:Add(player, "Crystals", reward.Crystals)
		table.insert(parts, "+" .. reward.Crystals .. " 💎")
	end
	if reward.Items then
		for itemId, count in reward.Items do
			services.InventoryService:Add(player, itemId, count, true)
		end
	end
	if reward.Cosmetic and Shop.Items[reward.Cosmetic] then
		services.ShopService:GiveCosmetic(player, reward.Cosmetic)
		table.insert(parts, Shop.Items[reward.Cosmetic].Name)
	end
	if reward.Xp and reward.Xp > 0 then
		services.ProgressionService:AddXp(player, reward.Xp)
		table.insert(parts, "+" .. reward.Xp .. " XP")
	end
	if reward.Pet then
		services.PetService:GrantPet(player, reward.Pet)
	end
	if not silent and #parts > 0 then
		local text = (reason and (reason .. ": ") or "") .. table.concat(parts, "  ")
		services.SecurityService:Notify(player, text, "Reward", "🎁")
		services.SecurityService:Fire(player, "Effect", "Reward", { Coins = reward.Coins, Crystals = reward.Crystals })
	end
end

return EconomyService
