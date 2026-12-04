--[[
	PetService — питомцы: получение, активный питомец, прокачка, формы, скины.

	Модель активного питомца создаётся сервером в workspace.Pets и видна всем
	игрокам (так питомцами можно хвастаться). Движение и анимации считает
	клиент каждого игрока (PetController) — это плавно и не нагружает сеть.
	Сервер лишь меняет атрибуты: Owner, PetId, Level, Emote ("Happy:123").
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pets = require(Shared.Config.Pets)
local Shop = require(Shared.Config.Shop)
local Progression = require(Shared.Logic.Progression)
local CreatureModel = require(Shared.Logic.CreatureModel)

local PetService = {}
PetService.Models = {} -- [player] = Model
local services
local petFolder

function PetService:Init(registry)
	services = registry
	petFolder = workspace:FindFirstChild("Pets") or Instance.new("Folder")
	petFolder.Name = "Pets"
	petFolder.Parent = workspace
end

function PetService:Start()
	services.SecurityService:OnEvent("Pet", { Args = { "string", "string?" }, Rate = 4 }, function(player, action, arg)
		if action == "Equip" and arg then
			self:Equip(player, arg)
		elseif action == "Unequip" then
			self:Equip(player, "")
		elseif action == "Feed" and arg then
			self:Feed(player, arg)
		elseif action == "Form" and arg then
			self:SetForm(player, arg)
		elseif action == "Skin" then
			self:SetSkin(player, arg or "")
		elseif action == "Pat" then
			self:Emote(player, "Happy")
		elseif action == "Show" then
			self:ShowOff(player)
		end
	end)

	services.PlayerDataService:OnLoaded(function(player, data)
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			self:Refresh(player)
		end)
		if player.Character then
			self:Refresh(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local model = self.Models[player]
		if model then
			model:Destroy()
		end
		self.Models[player] = nil
	end)
end

function PetService:Owns(player: Player, petId: string): boolean
	local d = services.PlayerDataService:Get(player)
	return d ~= nil and d.Pets[petId] ~= nil
end

-- Выдаёт питомца. Повторная выдача превращается в угощения (без дублей).
function PetService:GrantPet(player: Player, petId: string): boolean
	local d = services.PlayerDataService:Get(player)
	local def = Pets.Get(petId)
	if not d or not def then
		return false
	end
	if d.Pets[petId] then
		services.InventoryService:Add(player, "IceBerry", 3, true)
		services.SecurityService:Notify(player, def.Name .. " уже в коллекции — держи 3 ледяные ягоды!", "Pet", "🍓")
		return false
	end
	d.Pets[petId] = { Level = 1, Treats = 0, Form = "Base", Skin = "" }
	d.Discovered.Creatures[petId] = true
	services.PlayerDataService:Changed(player, "Pets")
	services.PlayerDataService:Changed(player, "Discovered")
	services.ProgressionService:RefreshStats(player)
	services.LeaderboardService:UpdateStats(player)

	local extra = {}
	if Pets.Rarities[def.Rarity].Order >= Pets.Rarities.Rare.Order then
		table.insert(extra, "PetObtained:RarePlus")
	end
	services.SecurityService:Notify(player, "Новое существо: " .. def.Name .. "!", "Pet", "🐾")
	services.SecurityService:Fire(player, "Effect", "PetObtained", { PetId = petId })
	services.ProgressionService:Reward(player, "CreatureFound")
	services.QuestService:Record(player, "PetObtained:" .. petId, 1, extra)

	-- Первый питомец сразу становится активным
	if d.ActivePet == "" then
		self:Equip(player, petId)
	end
	return true
end

function PetService:Equip(player: Player, petId: string)
	local d = services.PlayerDataService:Get(player)
	if not d then
		return
	end
	if petId ~= "" and not d.Pets[petId] then
		return
	end
	d.ActivePet = petId
	services.PlayerDataService:Changed(player, "ActivePet")
	self:Refresh(player)
end

function PetService:ActiveStat(player: Player, stat: string): number
	local d = services.PlayerDataService:Get(player)
	if not d or d.ActivePet == "" then
		return 0
	end
	local pet = d.Pets[d.ActivePet]
	if not pet then
		return 0
	end
	return Progression.PetStat(Pets, d.ActivePet, pet.Level, stat)
end

-- Цвета активного питомца с учётом формы и скина
function PetService:ColorsFor(petId: string, pet)
	local colors = Pets.ResolveForm(petId, pet.Form)
	if pet.Skin ~= "" then
		local skin = Shop.Items[pet.Skin]
		if skin and skin.Kind == "PetSkin" and skin.Pet == petId then
			colors = table.clone(colors)
			colors.Primary = skin.Primary or colors.Primary
			colors.Glow = skin.Glow or colors.Glow
		end
	end
	return colors
end

-- Пересоздаёт модель активного питомца рядом с игроком
function PetService:Refresh(player: Player)
	local old = self.Models[player]
	if old then
		old:Destroy()
		self.Models[player] = nil
	end
	local d = services.PlayerDataService:Get(player)
	if not d or d.ActivePet == "" then
		return
	end
	local petId = d.ActivePet
	local pet = d.Pets[petId]
	local def = Pets.Get(petId)
	if not pet or not def then
		return
	end
	local model = CreatureModel.Build(petId, def, self:ColorsFor(petId, pet), 1 + (pet.Level - 1) * 0.03)
	model.Name = "Pet_" .. player.UserId
	model:SetAttribute("Owner", player.UserId)
	model:SetAttribute("PetId", petId)
	model:SetAttribute("Level", pet.Level)
	model:SetAttribute("PetName", def.Name)
	model:SetAttribute("Rarity", def.Rarity)
	model:SetAttribute("Emote", "")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		model:PivotTo(root.CFrame * CFrame.new(2.5, 1, 2))
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(model, "Pet")
	model.Parent = petFolder
	self.Models[player] = model
end

-- Эмоция питомца: Happy | Surprised | Sleep | Scared | Morph | Show
function PetService:Emote(player: Player, emote: string)
	local model = self.Models[player]
	if model then
		model:SetAttribute("Emote", emote .. ":" .. tostring(os.clock()))
	end
end

-- Похвастаться питомцем: эффект видят все рядом
function PetService:ShowOff(player: Player)
	local d = services.PlayerDataService:Get(player)
	local model = self.Models[player]
	if not d or not model then
		return
	end
	self:Emote(player, "Show")
	local def = Pets.Get(d.ActivePet)
	local pet = d.Pets[d.ActivePet]
	local origin = model:GetPivot().Position
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local char = other.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - origin).Magnitude < 60 then
				services.SecurityService:Notify(other, player.DisplayName .. " показывает " .. def.Name .. " (ур. " .. pet.Level .. ")", "Pet", "✨")
			end
		end
	end
end

-- Кормление ледяными ягодами: прогресс уровня питомца
function PetService:Feed(player: Player, petId: string)
	local d = services.PlayerDataService:Get(player)
	if not d then
		return
	end
	local pet = d.Pets[petId]
	if not pet then
		return
	end
	if pet.Level >= Pets.MaxLevel then
		services.SecurityService:Notify(player, "Питомец уже максимального уровня!", "Info", "⭐")
		return
	end
	if not services.InventoryService:Remove(player, "IceBerry", 1) then
		services.SecurityService:Notify(player, "Нужны ледяные ягоды — ищи их в ледяном мире.", "Error", "🍓")
		return
	end
	pet.Treats += 1
	local need = Pets.TreatsPerLevel(pet.Level)
	if pet.Treats >= need then
		pet.Treats = 0
		pet.Level += 1
		local def = Pets.Get(petId)
		services.SecurityService:Notify(player, def.Name .. " вырос до уровня " .. pet.Level .. "!", "Pet", "🌟")
		for _, form in def.Forms do
			if form.Level == pet.Level then
				services.SecurityService:Notify(player, "Открыта новая форма: " .. form.Name, "Pet", "🔮")
			end
		end
		if d.ActivePet == petId then
			self:Refresh(player)
		end
	end
	services.PlayerDataService:Changed(player, "Pets")
	if d.ActivePet == petId then
		self:Emote(player, "Happy")
	end
end

function PetService:SetForm(player: Player, formId: string)
	local d = services.PlayerDataService:Get(player)
	if not d or d.ActivePet == "" then
		return
	end
	local pet = d.Pets[d.ActivePet]
	local def = Pets.Get(d.ActivePet)
	for _, form in def.Forms do
		if form.Id == formId then
			if pet.Level < form.Level then
				services.SecurityService:Notify(player, "Форма откроется на уровне " .. form.Level, "Error", "🔒")
				return
			end
			pet.Form = formId
			pet.Skin = ""
			services.PlayerDataService:Changed(player, "Pets")
			self:Emote(player, "Morph")
			task.delay(0.4, function()
				self:Refresh(player)
			end)
			return
		end
	end
end

function PetService:SetSkin(player: Player, skinId: string)
	local d = services.PlayerDataService:Get(player)
	if not d or d.ActivePet == "" then
		return
	end
	local pet = d.Pets[d.ActivePet]
	if skinId ~= "" then
		local skin = Shop.Items[skinId]
		if not skin or skin.Kind ~= "PetSkin" or skin.Pet ~= d.ActivePet or not d.Cosmetics.Owned[skinId] then
			return
		end
	end
	pet.Skin = skinId
	services.PlayerDataService:Changed(player, "Pets")
	self:Refresh(player)
end

return PetService
