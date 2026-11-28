--[[
	BaseService — личные исследовательские базы в жилом отсеке лобби.

	  * Каждый игрок при входе получает свободный участок; его база
	    собирается из сохранения (питомцы на пьедесталах, украшения в слотах,
	    полка трофеев, стенд инструментов).
	  * Менять базу может ТОЛЬКО владелец (проверка на сервере).
	  * Посещать чужие базы можно через меню "Базы": персонаж переносится
	    к участку. Гости ничего не могут изменить.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shop = require(Shared.Config.Shop)
local Pets = require(Shared.Config.Pets)
local Achievements = require(Shared.Config.Achievements)
local Tools = require(Shared.Config.Tools)
local CreatureModel = require(Shared.Logic.CreatureModel)

local Build = require(script.Parent.Parent:WaitForChild("World").Build)

local BaseService = {}
BaseService.Assigned = {} -- [player] = plotInfo
BaseService.Signatures = {} -- [player] = строка состояния (чтобы не перестраивать зря)
local services

-- Положение слотов украшений относительно центра участка
local DECOR_SLOTS = {
	CFrame.new(-7, 0.6, 2), CFrame.new(-3, 0.6, 6), CFrame.new(3, 0.6, 6),
	CFrame.new(7, 0.6, 2), CFrame.new(-6, 0.6, -4), CFrame.new(6, 0.6, -4),
}
local PET_SPOTS = { CFrame.new(-6, 0, 9), CFrame.new(-2, 0, 9), CFrame.new(2, 0, 9), CFrame.new(6, 0, 9) }

function BaseService:Init(registry)
	services = registry
end

function BaseService:Start()
	if services.ExpeditionService.IsExpeditionServer then
		return
	end
	services.SecurityService:OnEvent("Base", { Args = { "string", "string?", "string?" }, Rate = 4 }, function(player, action, a, b)
		if action == "Place" and a and b then
			self:Place(player, tonumber(a), b)
		elseif action == "Clear" and a then
			self:Place(player, tonumber(a), "")
		elseif action == "Visit" and a then
			self:Visit(player, tonumber(a))
		elseif action == "Home" then
			self:Visit(player, player.UserId)
		end
	end)
	services.SecurityService:OnQuery("Bases", function()
		local list = {}
		for p, plot in self.Assigned do
			table.insert(list, { UserId = p.UserId, Name = p.DisplayName, Plot = plot.Index })
		end
		return list
	end)
	services.PlayerDataService:OnLoaded(function(player)
		self:Assign(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self:Unassign(player)
	end)
	task.spawn(function()
		while true do
			task.wait(15)
			for player in self.Assigned do
				self:Render(player, false)
			end
		end
	end)
end

function BaseService:Assign(player: Player)
	local lobby = services.WorldService.Lobby
	if not lobby or self.Assigned[player] then
		return
	end
	local taken = {}
	for _, plot in self.Assigned do
		taken[plot.Index] = true
	end
	for _, plot in lobby.Plots do
		if not taken[plot.Index] then
			self.Assigned[player] = plot
			plot.Sign.Text = "База: " .. player.DisplayName
			plot.Model:SetAttribute("Owner", player.UserId)
			player:SetAttribute("Plot", plot.Index)
			self:Render(player, true)
			return
		end
	end
	-- Свободных участков нет (сервер переполнен) — база появится на другом сервере
	services.SecurityService:Notify(player, "Все базы на этом сервере заняты — твоя база ждёт тебя на другом сервере.", "Info", "🏠")
end

function BaseService:Unassign(player: Player)
	local plot = self.Assigned[player]
	if plot then
		local content = plot.Model:FindFirstChild("Content")
		if content then
			content:Destroy()
		end
		plot.Sign.Text = "Свободная база"
		plot.Model:SetAttribute("Owner", nil)
	end
	self.Assigned[player] = nil
	self.Signatures[player] = nil
end

local function decorModel(parent: Instance, itemId: string, cf: CFrame)
	local item = Shop.Items[itemId]
	local color = item and item.Color or Color3.new(1, 1, 1)
	local model = Build.Model(parent, itemId)
	local base = cf.Position
	if itemId == "Decor_IceLamp" then
		Build.Pillar(model, base, 4, 0.6, Color3.fromRGB(200, 220, 240), Enum.Material.Glacier)
		local orb = Build.Ball(model, base + Vector3.new(0, 4.6, 0), 1.4, color, Enum.Material.Neon)
		Build.Light(orb, color, 14, 1.4)
	elseif itemId == "Decor_CrystalPlant" then
		Build.Pillar(model, base, 1.2, 2, Color3.fromRGB(140, 100, 80), Enum.Material.Wood)
		for i = 1, 4 do
			Build.Part(model, { Size = Vector3.new(0.5, 2 + i * 0.4, 0.5), CFrame = CFrame.new(base + Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, i * 1.6, 0.35), Color = color, Material = Enum.Material.Neon })
		end
	elseif itemId == "Decor_SnowGlobe" then
		Build.Pillar(model, base, 1, 2.4, Color3.fromRGB(150, 100, 70), Enum.Material.Wood)
		Build.Ball(model, base + Vector3.new(0, 2.4, 0), 2.8, color, Enum.Material.Glass, { Transparency = 0.5 })
		Build.Wedge(model, { Size = Vector3.new(0.8, 1.4, 0.8), CFrame = CFrame.new(base + Vector3.new(0, 2.2, 0)), Color = Color3.fromRGB(140, 220, 170), Material = Enum.Material.Neon })
	elseif itemId == "Decor_Rug" then
		Build.Part(model, { Size = Vector3.new(6, 0.1, 4), CFrame = CFrame.new(base + Vector3.new(0, 0.05, 0)), Color = color, Material = Enum.Material.Fabric, CanCollide = false })
		Build.Part(model, { Size = Vector3.new(5, 0.12, 3), CFrame = CFrame.new(base + Vector3.new(0, 0.06, 0)), Color = Color3.fromRGB(214, 172, 92), Material = Enum.Material.Fabric, CanCollide = false, Transparency = 0.5 })
	elseif itemId == "Decor_Telescope" then
		for i = 1, 3 do
			Build.Part(model, { Size = Vector3.new(0.25, 3, 0.25), CFrame = CFrame.new(base + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, i * 2.09, 0.3), Color = Color3.fromRGB(80, 60, 50), Material = Enum.Material.Wood })
		end
		Build.Part(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.4, 0.8, 0.8), CFrame = CFrame.new(base + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, 0.6, 0.6), Color = color, Material = Enum.Material.Metal, Reflectance = 0.2 })
	else -- Fountain и всё новое
		Build.Pillar(model, base, 0.8, 4, Color3.fromRGB(180, 210, 240), Enum.Material.Glacier)
		Build.Pillar(model, base + Vector3.new(0, 0.8, 0), 1.6, 1, Color3.fromRGB(200, 230, 250), Enum.Material.Glacier)
		local top = Build.Ball(model, base + Vector3.new(0, 2.8, 0), 1.2, color, Enum.Material.Neon)
		Build.Particles(top, "Sparkle", color, 10)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	return model
end

function BaseService:Render(player: Player, force: boolean)
	local plot = self.Assigned[player]
	local d = services.PlayerDataService:Get(player)
	if not plot or not d then
		return
	end
	-- Подпись состояния: если ничего не изменилось, не перестраиваем
	local petIds = {}
	for _, petId in Pets.Order do
		if d.Pets[petId] then
			table.insert(petIds, petId .. d.Pets[petId].Level)
		end
	end
	local decor = {}
	for i = 1, Shop.BaseDecorSlots do
		table.insert(decor, d.Base.Decor[tostring(i)] or "-")
	end
	local achieved = 0
	for _ in d.Achievements do
		achieved += 1
	end
	local signature = table.concat(petIds, ",") .. "|" .. table.concat(decor, ",") .. "|" .. achieved .. "|" .. d.Tools.Scanner .. d.Tools.Lantern .. d.Tools.Extractor .. d.Tools.Compass
	if not force and self.Signatures[player] == signature then
		return
	end
	self.Signatures[player] = signature

	local old = plot.Model:FindFirstChild("Content")
	if old then
		old:Destroy()
	end
	local content = Build.Folder(plot.Model, "Content")
	local cf = plot.CFrame

	-- Питомцы на пьедесталах (до 4 из коллекции)
	local shown = 0
	for _, petId in Pets.Order do
		local pet = d.Pets[petId]
		if pet and shown < #PET_SPOTS then
			shown += 1
			local spot = cf * PET_SPOTS[shown]
			Build.Pillar(content, spot.Position, 2, 3, Color3.fromRGB(214, 172, 92), Enum.Material.Metal)
			local def = Pets.Get(petId)
			local model = CreatureModel.Build(petId, def, services.PetService:ColorsFor(petId, pet), 0.8)
			model:PivotTo(spot * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, math.rad(180), 0))
			model.Parent = content
			Build.Float(model, 0.25, 0.3)
		end
	end
	-- Украшения
	for i = 1, Shop.BaseDecorSlots do
		local itemId = d.Base.Decor[tostring(i)]
		local slotCf = cf * DECOR_SLOTS[i]
		if itemId and Shop.Items[itemId] then
			decorModel(content, itemId, slotCf)
		else
			local marker = Build.Part(content, { Size = Vector3.new(2.4, 0.1, 2.4), CFrame = slotCf, Color = Color3.fromRGB(120, 200, 255), Material = Enum.Material.Neon, Transparency = 0.75, CanCollide = false })
			marker.CastShadow = false
		end
	end
	-- Полка трофеев
	local shelf = Build.Part(content, { Size = Vector3.new(10, 0.5, 1.5), CFrame = cf * CFrame.new(0, 6, 10.2), Color = Color3.fromRGB(120, 78, 48), Material = Enum.Material.WoodPlanks })
	local count = math.min(achieved, 8)
	for i = 1, count do
		Build.Part(content, { Size = Vector3.new(0.7, 1.2, 0.7), CFrame = shelf.CFrame * CFrame.new(-4.4 + (i - 1) * 1.25, 0.85, 0), Color = Color3.fromRGB(255, 210, 90), Material = Enum.Material.Metal, Reflectance = 0.3 })
	end
	Build.Label(shelf, "🏆 " .. achieved .. "/" .. #Achievements.List .. "  ⭐ Ур. " .. d.Level, Color3.fromRGB(255, 230, 160), 2.5, 7)
	-- Стенд оборудования
	local rack = Build.Part(content, { Size = Vector3.new(0.6, 4, 6), CFrame = cf * CFrame.new(-12.4, 2, 2), Color = Color3.fromRGB(40, 48, 78), Material = Enum.Material.Metal })
	local lines = {}
	for _, toolId in Tools.Order do
		table.insert(lines, Tools.List[toolId].Name .. ": " .. (d.Tools[toolId] or 1))
	end
	Build.Label(rack, table.concat(lines, "\n"), Color3.fromRGB(170, 230, 255), 3.5, 8)
end

function BaseService:Place(player: Player, slot: number?, itemId: string)
	local d = services.PlayerDataService:Get(player)
	if not d or not slot or slot ~= math.floor(slot) or slot < 1 or slot > Shop.BaseDecorSlots then
		return
	end
	if services.ExpeditionService:GetContext(player) then
		return
	end
	if itemId ~= "" then
		local item = Shop.Items[itemId]
		if not item or item.Kind ~= "Decor" or not d.Cosmetics.Owned[itemId] then
			return
		end
		-- Один купленный предмет — одно место
		for key, placed in d.Base.Decor do
			if placed == itemId then
				d.Base.Decor[key] = nil
			end
		end
		d.Base.Decor[tostring(slot)] = itemId
	else
		d.Base.Decor[tostring(slot)] = nil
	end
	services.PlayerDataService:Changed(player, "Base")
	self:Render(player, true)
end

function BaseService:Visit(player: Player, targetUserId: number?)
	if not targetUserId or services.ExpeditionService:GetContext(player) then
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	local plot = target and self.Assigned[target]
	local character = player.Character
	if not plot or not character then
		return
	end
	character:PivotTo(plot.CFrame * CFrame.new(0, 4, -8) * CFrame.Angles(0, math.rad(180), 0))
	if target ~= player then
		services.SecurityService:Notify(player, "Ты в гостях у " .. target.DisplayName .. ". Можно смотреть, но не трогать 🙂", "Info", "🏠")
		services.SecurityService:Notify(target, player.DisplayName .. " пришёл посмотреть твою базу!", "Info", "👀")
	end
end

return BaseService
