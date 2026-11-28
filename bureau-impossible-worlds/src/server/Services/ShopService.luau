--[[
	ShopService — косметический магазин за Research Coins / Energy Crystals,
	Game Pass и Developer Products через MarketplaceService.

	Робуксы: только косметика. ProcessReceipt выдаёт товар один раз — номер
	покупки (PurchaseId) запоминается в профиле, повторный вызов с тем же
	номером просто подтверждается без повторной выдачи.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shop = require(Shared.Config.Shop)
local GameConfig = require(Shared.Config.GameConfig)
local DataSchema = require(Shared.Logic.DataSchema)

local ShopService = {}
local services
ShopService.PassCache = {} -- [player] = { [passKey] = true }

local productHandlers = {}

function ShopService:Init(registry)
	services = registry
end

function ShopService:Start()
	services.SecurityService:OnEvent("Shop", { Args = { "string", "string?" }, Rate = 3 }, function(player, action, itemId)
		if action == "Buy" and itemId then
			self:Buy(player, itemId)
		elseif action == "EquipTrail" then
			self:EquipTrail(player, itemId or "")
		end
	end)

	services.SecurityService:OnEvent("BuyRobux", { Args = { "string" }, Rate = 1 }, function(player, key)
		local productId = GameConfig.Monetization.DeveloperProducts[key]
		local passId = GameConfig.Monetization.GamePasses[key]
		if productId and productId > 0 then
			MarketplaceService:PromptProductPurchase(player, productId)
		elseif passId and passId > 0 then
			MarketplaceService:PromptGamePassPurchase(player, passId)
		else
			services.SecurityService:Notify(player, "Этот товар ещё не настроен.", "Error")
		end
	end)

	services.PlayerDataService:OnLoaded(function(player, data)
		for _, id in Shop.Starter do
			data.Cosmetics.Owned[id] = true
		end
		services.PlayerDataService:Changed(player, "Cosmetics")
		self:CheckPasses(player)
		player.CharacterAdded:Connect(function(character)
			task.wait(0.3)
			self:ApplyTrail(player, character)
		end)
		if player.Character then
			self:ApplyTrail(player, player.Character)
		end
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased then
			self:CheckPasses(player)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		self.PassCache[player] = nil
	end)

	-- Салют в лобби: чистая косметика для всех
	productHandlers.LobbyFireworks = function(player)
		services.SecurityService:FireAll("Effect", "Fireworks", { From = player.DisplayName })
		services.SecurityService:Notify(player, "Салют запущен! Спасибо, что поддерживаешь Бюро 💙", "Reward", "🎆")
		return true
	end

	MarketplaceService.ProcessReceipt = function(receipt)
		return self:ProcessReceipt(receipt)
	end
end

function ShopService:CheckPasses(player: Player)
	local cache = {}
	for key, passId in GameConfig.Monetization.GamePasses do
		if passId > 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
			if ok and owns then
				cache[key] = true
			end
		end
	end
	self.PassCache[player] = cache
	-- Косметика, привязанная к пропуску
	local d = services.PlayerDataService:Get(player)
	if d then
		for itemId, item in Shop.Items do
			if item.GamePass and cache[item.GamePass] then
				d.Cosmetics.Owned[itemId] = true
			end
		end
		if cache.Supporter then
			player:SetAttribute("Supporter", true)
		end
		services.PlayerDataService:Changed(player, "Cosmetics")
	end
end

function ShopService:GiveCosmetic(player: Player, itemId: string)
	local d = services.PlayerDataService:Get(player)
	if d and Shop.Items[itemId] then
		d.Cosmetics.Owned[itemId] = true
		services.PlayerDataService:Changed(player, "Cosmetics")
	end
end

function ShopService:Buy(player: Player, itemId: string)
	local d = services.PlayerDataService:Get(player)
	local item = Shop.Items[itemId]
	if not d or not item then
		return
	end
	if d.Cosmetics.Owned[itemId] then
		services.SecurityService:Notify(player, "Уже куплено!", "Info")
		return
	end
	if not item.Price then
		services.SecurityService:Notify(player, "Этот предмет нельзя купить за монеты.", "Error")
		return
	end
	if item.RequiredLevel and d.Level < item.RequiredLevel then
		services.SecurityService:Notify(player, "Нужен уровень " .. item.RequiredLevel, "Error", "🔒")
		return
	end
	if not services.EconomyService:Spend(player, item.Price) then
		services.SecurityService:Notify(player, "Не хватает валюты.", "Error", "🪙")
		return
	end
	d.Cosmetics.Owned[itemId] = true
	services.PlayerDataService:Changed(player, "Cosmetics")
	services.SecurityService:Notify(player, "Куплено: " .. item.Name, "Reward", "🛍️")
	if item.Kind == "Trail" then
		self:EquipTrail(player, itemId)
	elseif item.Kind == "PetSkin" and d.ActivePet == item.Pet then
		services.PetService:SetSkin(player, itemId)
	end
end

function ShopService:EquipTrail(player: Player, itemId: string)
	local d = services.PlayerDataService:Get(player)
	if not d then
		return
	end
	if itemId ~= "" then
		local item = Shop.Items[itemId]
		if not item or item.Kind ~= "Trail" or not d.Cosmetics.Owned[itemId] then
			return
		end
	end
	d.Cosmetics.Trail = itemId
	services.PlayerDataService:Changed(player, "Cosmetics")
	if player.Character then
		self:ApplyTrail(player, player.Character)
	end
end

function ShopService:ApplyTrail(player: Player, character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local old = root:FindFirstChild("BureauTrail")
	if old then
		old:Destroy()
	end
	for _, name in { "TrailA0", "TrailA1" } do
		local a = root:FindFirstChild(name)
		if a then
			a:Destroy()
		end
	end
	local d = services.PlayerDataService:Get(player)
	if not d or d.Cosmetics.Trail == "" then
		return
	end
	local item = Shop.Items[d.Cosmetics.Trail]
	if not item then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailA0"
	a0.Position = Vector3.new(0, 0.8, 0.4)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailA1"
	a1.Position = Vector3.new(0, -0.9, 0.4)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Name = "BureauTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(item.Color, item.Color:Lerp(Color3.new(1, 1, 1), 0.6))
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = 0.6
	trail.LightEmission = 0.8
	trail.FaceCamera = true
	trail.Parent = root
end

function ShopService:ProcessReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local d = services.PlayerDataService:Get(player)
	if not d then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if table.find(d.Purchases, receipt.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local key
	for k, id in GameConfig.Monetization.DeveloperProducts do
		if id == receipt.ProductId then
			key = k
		end
	end
	local handler = key and productHandlers[key]
	if not handler then
		warn("[Shop] Неизвестный товар " .. tostring(receipt.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, granted = pcall(handler, player)
	if not ok or not granted then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	table.insert(d.Purchases, receipt.PurchaseId)
	while #d.Purchases > DataSchema.MaxPurchaseHistory do
		table.remove(d.Purchases, 1)
	end
	-- Сохраняем сразу, чтобы покупка не потерялась при сбое сервера
	if not services.PlayerDataService:SaveProfile(player, false) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

return ShopService
