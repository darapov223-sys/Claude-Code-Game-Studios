--[[
	Menus — все окна игры:
	  Expedition (терминал), Inventory, Collection (+ меню питомца), Quests,
	  Map, Shop, Upgrades, Profile, Settings, Base.
	Окна только показывают данные и отправляют просьбы серверу —
	сервер проверяет каждое действие.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Items = require(Shared.Config.Items)
local Pets = require(Shared.Config.Pets)
local Quests = require(Shared.Config.Quests)
local Achievements = require(Shared.Config.Achievements)
local Shop = require(Shared.Config.Shop)
local Tools = require(Shared.Config.Tools)
local Zones = require(Shared.Config.Zones)
local Levels = require(Shared.Config.Levels)
local GameConfig = require(Shared.Config.GameConfig)
local Progression = require(Shared.Logic.Progression)
local CreatureModel = require(Shared.Logic.CreatureModel)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.Controllers.State)

local Menus = {}
local T = Kit.Theme
local localPlayer = Players.LocalPlayer
local selectedPet = nil
local thumbCache = {}

local function fire(remote: string, ...)
	Net.Get(remote):FireServer(...)
end

local function query(kind: string, arg)
	local ok, result = pcall(function()
		return Net.Get("Query"):InvokeServer(kind, arg)
	end)
	return ok and result or nil
end

local function header(parent, text: string, order: number)
	return Kit.Text(parent, text, 24, { Font = T.Title, TextColor3 = T.Gold, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34) })
end

local function avatar(parent, userId: number, size: number)
	local image = Kit.Make("ImageLabel", parent, { Size = UDim2.fromOffset(size, size), BackgroundColor3 = T.Bg })
	Kit.Corner(image, size)
	task.spawn(function()
		if not thumbCache[userId] then
			local ok, content = pcall(function()
				return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			thumbCache[userId] = ok and content or ""
		end
		image.Image = thumbCache[userId]
	end)
	return image
end

-- 3D-превью существа в интерфейсе
local function creatureViewport(parent, petId: string, colors, silhouette: boolean, size: number)
	local viewport = Kit.Make("ViewportFrame", parent, {
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 220),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-1, -1, -1),
	})
	local def = Pets.Get(petId)
	if not def then
		return viewport
	end
	local model = CreatureModel.Build(petId, def, colors or Pets.ResolveForm(petId, "Base"), 1)
	model:PivotTo(CFrame.Angles(0, math.rad(200), 0))
	if silhouette then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = Color3.fromRGB(15, 18, 35)
				d.Material = Enum.Material.SmoothPlastic
			end
		end
	end
	model.Parent = viewport
	local camera = Kit.Make("Camera", viewport, { FieldOfView = 40 })
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 1, -7.5), Vector3.new(0, 0.2, 0))
	viewport.CurrentCamera = camera
	return viewport
end

local function priceText(price): string
	if not price then
		return "—"
	end
	local parts = {}
	if price.Coins and price.Coins > 0 then
		table.insert(parts, price.Coins .. " 🪙")
	end
	if price.Crystals and price.Crystals > 0 then
		table.insert(parts, price.Crystals .. " 💎")
	end
	return table.concat(parts, " + ")
end

---------------------------------------------------------------------------
-- Терминал экспедиций
---------------------------------------------------------------------------
local function renderExpedition(content)
	Kit.List(content, 10)
	local team = State.Team
	local d = State.Data
	if State.Expedition and State.Expedition.Active then
		header(content, "Ты уже в экспедиции!", 1)
		Kit.Text(content, "Участники: " .. table.concat(State.Expedition.Members or {}, ", "), 18, { LayoutOrder = 2 })
		return
	end
	if not team then
		header(content, "🧊 Мир №1: Inside the Fridge", 1)
		Kit.Text(content, "Внутри холодильника — целая ледяная планета. Собери команду до 4 исследователей или отправляйся один.", 18, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 48), TextColor3 = T.Muted })
		local row = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, LayoutOrder = 3 })
		Kit.List(row, 10, true)
		Kit.Button(row, "👥 Открытая команда", T.Accent, function()
			fire("Expedition", "Create", "open")
		end, { Size = UDim2.fromOffset(220, 52), TextSize = 18 })
		Kit.Button(row, "✉️ По приглашениям", T.Pink, function()
			fire("Expedition", "Create", "closed")
		end, { Size = UDim2.fromOffset(220, 52), TextSize = 18 })
		Kit.Button(row, "🚀 Играть одному", T.Gold, function()
			fire("Expedition", "Solo")
			Kit.Close()
		end, { Size = UDim2.fromOffset(220, 52), TextSize = 18 })
		header(content, "Открытые команды", 4)
		local list = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 5 })
		Kit.List(list, 6)
		Kit.Text(list, "Ищем команды…", 16, { TextColor3 = T.Muted })
		task.spawn(function()
			local teams = query("Teams") or {}
			for _, c in list:GetChildren() do
				if c:IsA("TextLabel") then
					c:Destroy()
				end
			end
			if #teams == 0 then
				Kit.Text(list, "Пока нет открытых команд — создай свою!", 16, { TextColor3 = T.Muted })
			end
			for i, info in teams do
				local card = Kit.Card(list, { Size = UDim2.new(1, -10, 0, 56), LayoutOrder = i })
				Kit.Text(card, "Команда " .. info.LeaderName .. "   " .. info.Count .. "/" .. info.Max, 20, { Position = UDim2.fromOffset(14, 14), Size = UDim2.new(1, -170, 0, 26) })
				Kit.Button(card, "Вступить", T.Green, function()
					fire("Expedition", "Join", info.Id)
				end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(140, 40), TextSize = 18 })
			end
		end)
		Kit.Button(content, "💌 Позвать друзей в игру", T.PanelLight, function()
			pcall(function()
				SocialService:PromptGameInvite(localPlayer)
			end)
		end, { Size = UDim2.fromOffset(300, 46), TextSize = 18, LayoutOrder = 6, TextColor3 = T.Text })
		if State.Rejoinable then
			Kit.Button(content, "🧊 Вернуться в свою экспедицию", T.Gold, function()
				fire("Expedition", "Rejoin")
			end, { Size = UDim2.fromOffset(340, 46), TextSize = 18, LayoutOrder = 7 })
		end
		return
	end

	-- В команде
	local isLeader = team.Leader == localPlayer.UserId
	header(content, "Команда " .. #team.Members .. "/" .. team.Max .. (team.Open and "  · открытая" or "  · по приглашениям"), 1)
	local slots = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 190), BackgroundTransparency = 1, LayoutOrder = 2 })
	Kit.List(slots, 10, true)
	for i = 1, team.Max do
		local m = team.Members[i]
		local card = Kit.Card(slots, { Size = UDim2.fromOffset(164, 186), LayoutOrder = i })
		if m then
			local pic = avatar(card, m.UserId, 80)
			pic.Position = UDim2.new(0.5, -40, 0, 10)
			Kit.Text(card, (m.IsLeader and "👑 " or "") .. m.DisplayName, 17, { Font = T.Title, Position = UDim2.fromOffset(6, 94), Size = UDim2.new(1, -12, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd })
			Kit.Text(card, "Ур. " .. m.Level, 15, { Position = UDim2.fromOffset(6, 116), Size = UDim2.new(1, -12, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = T.Muted })
			Kit.Text(card, m.Ready and "✅ Готов" or "⏳ Ждём…", 17, { Position = UDim2.fromOffset(6, 136), Size = UDim2.new(1, -12, 0, 20), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = m.Ready and T.Green or T.Gold })
			if isLeader and not m.IsLeader then
				Kit.Button(card, "Исключить", T.Red, function()
					fire("Expedition", "Kick", tostring(m.UserId))
				end, { Position = UDim2.new(0.5, -55, 1, -30), Size = UDim2.fromOffset(110, 26), TextSize = 13 })
			end
		else
			Kit.Text(card, "Свободно", 18, { Position = UDim2.fromOffset(0, 80), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = T.Muted })
		end
	end
	local row = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, LayoutOrder = 3 })
	Kit.List(row, 10, true)
	if isLeader then
		local allReady = true
		for _, m in team.Members do
			allReady = allReady and m.Ready
		end
		Kit.Button(row, team.State == "Launching" and "Запуск…" or "🚀 Начать экспедицию", allReady and T.Gold or T.PanelLight, function()
			fire("Expedition", "Start")
		end, { Size = UDim2.fromOffset(250, 52), TextSize = 18 })
		Kit.Button(row, team.Open and "🔒 Закрыть" or "🔓 Открыть", T.PanelLight, function()
			fire("Expedition", "SetOpen", team.Open and "0" or "1")
		end, { Size = UDim2.fromOffset(150, 52), TextSize = 17, TextColor3 = T.Text })
	else
		local me
		for _, m in team.Members do
			if m.UserId == localPlayer.UserId then
				me = m
			end
		end
		Kit.Button(row, me and me.Ready and "Не готов" or "✅ Я готов", me and me.Ready and T.PanelLight or T.Green, function()
			fire("Expedition", "Ready", me and me.Ready and "0" or "1")
		end, { Size = UDim2.fromOffset(200, 52), TextSize = 18 })
	end
	Kit.Button(row, "Покинуть", T.Red, function()
		fire("Expedition", "Leave")
	end, { Size = UDim2.fromOffset(150, 52), TextSize = 18 })

	if #team.Members < team.Max then
		header(content, "Пригласить игроков с этого сервера", 4)
		local list = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 5 })
		Kit.Grid(list, Vector2.new(220, 48), 8)
		local inTeam = {}
		for _, m in team.Members do
			inTeam[m.UserId] = true
		end
		for _, p in Players:GetPlayers() do
			if not inTeam[p.UserId] then
				Kit.Button(list, "✉️ " .. p.DisplayName, T.Accent, function()
					fire("Expedition", "Invite", tostring(p.UserId))
				end, { TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd })
			end
		end
		Kit.Button(content, "💌 Позвать друзей в игру", T.PanelLight, function()
			pcall(function()
				SocialService:PromptGameInvite(localPlayer)
			end)
		end, { Size = UDim2.fromOffset(300, 46), TextSize = 18, LayoutOrder = 6, TextColor3 = T.Text })
	end
	Kit.Text(content, "Совет: в Кристальной пещере есть загадка для нескольких игроков — с друзьями её решить проще!", 15, { LayoutOrder = 7, TextColor3 = T.Muted, Size = UDim2.new(1, 0, 0, 40) })
end

---------------------------------------------------------------------------
-- Инвентарь
---------------------------------------------------------------------------
local function renderInventory(content)
	local d = State.Data
	Kit.List(content, 10)
	header(content, "🪙 " .. d.Coins .. " монет     💎 " .. d.Crystals .. " кристаллов", 1)
	local grid = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2 })
	Kit.Grid(grid, Vector2.new(220, 120), 10)
	local any = false
	for i, itemId in Items.Order do
		local count = d.Inventory[itemId] or 0
		if count > 0 then
			any = true
			local def = Items.Get(itemId)
			local card = Kit.Card(grid, { LayoutOrder = i })
			Kit.Icon(card, "❄", 40, def.Color).Position = UDim2.fromOffset(10, 10)
			Kit.Text(card, def.Name, 17, { Font = T.Title, Position = UDim2.fromOffset(58, 8), Size = UDim2.new(1, -64, 0, 40) })
			Kit.Text(card, "× " .. count, 22, { Font = T.Title, Position = UDim2.fromOffset(58, 48), Size = UDim2.new(1, -64, 0, 24), TextColor3 = T.Gold })
			Kit.Text(card, def.Description, 12, { Position = UDim2.fromOffset(10, 76), Size = UDim2.new(1, -20, 0, 40), TextColor3 = T.Muted })
		end
	end
	if not any then
		Kit.Text(grid, "Сумка пуста. Ресурсы собираются в экспедициях!", 18, { TextColor3 = T.Muted, Size = UDim2.fromOffset(400, 30) })
	end
	header(content, "🔧 Инструменты", 3)
	local tools = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 4 })
	Kit.Grid(tools, Vector2.new(220, 60), 10)
	for i, toolId in Tools.Order do
		local card = Kit.Card(tools, { LayoutOrder = i })
		Kit.Text(card, Tools.List[toolId].Name, 15, { Font = T.Title, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 20) })
		Kit.Text(card, "Уровень " .. d.Tools[toolId] .. "/" .. #Tools.List[toolId].Levels, 15, { Position = UDim2.fromOffset(10, 30), Size = UDim2.new(1, -20, 0, 20), TextColor3 = T.Accent })
	end
	Kit.Text(content, "Ресурсы можно сдать за монеты у стойки Люми в магазине Бюро.", 15, { LayoutOrder = 5, TextColor3 = T.Muted })
end

---------------------------------------------------------------------------
-- Коллекция и меню питомца
---------------------------------------------------------------------------
local function renderPetDetail(content, petId: string)
	local d = State.Data
	local def = Pets.Get(petId)
	local pet = d.Pets[petId]
	local rarity = Pets.Rarities[def.Rarity]
	Kit.List(content, 10)
	Kit.Button(content, "◀ К коллекции", T.PanelLight, function()
		selectedPet = nil
		Kit.Refresh("Collection")
	end, { Size = UDim2.fromOffset(180, 40), TextSize = 16, LayoutOrder = 0, TextColor3 = T.Text })
	local top = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 220), BackgroundTransparency = 1, LayoutOrder = 1 })
	local colors = Pets.ResolveForm(petId, pet.Form)
	local skin = pet.Skin ~= "" and Shop.Items[pet.Skin]
	if skin then
		colors = table.clone(colors)
		colors.Primary = skin.Primary or colors.Primary
		colors.Glow = skin.Glow or colors.Glow
	end
	creatureViewport(top, petId, colors, false, 220)
	local info = Kit.Make("Frame", top, { Position = UDim2.fromOffset(236, 0), Size = UDim2.new(1, -240, 1, 0), BackgroundTransparency = 1 })
	Kit.List(info, 4)
	Kit.Text(info, def.Name, 32, { Font = T.Title, LayoutOrder = 1 })
	Kit.Text(info, rarity.Label .. "  ·  Уровень " .. pet.Level .. "/" .. Pets.MaxLevel, 18, { LayoutOrder = 2, TextColor3 = rarity.Color })
	Kit.Text(info, def.Description, 16, { LayoutOrder = 3, TextColor3 = T.Muted, Size = UDim2.new(1, 0, 0, 44) })
	for i, stat in { { "Luck", "🍀 Удача (+% монет)" }, { "Sense", "📡 Чутьё (+м к сканеру)" }, { "Glow", "✨ Сияние (+м к фонарю)" } } do
		Kit.Text(info, stat[2] .. ": " .. string.format("%.1f", Progression.PetStat(Pets, petId, pet.Level, stat[1])), 16, { LayoutOrder = 3 + i })
	end
	-- Прокачка
	if pet.Level < Pets.MaxLevel then
		local need = Pets.TreatsPerLevel(pet.Level)
		Kit.Text(content, "Угощения до следующего уровня: " .. pet.Treats .. "/" .. need .. "   (у тебя 🍓 " .. (d.Inventory.IceBerry or 0) .. ")", 17, { LayoutOrder = 2 })
		local barHolder = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1, LayoutOrder = 3 })
		Kit.ProgressBar(barHolder, pet.Treats / need, T.Pink, 14)
	end
	local row = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, LayoutOrder = 4 })
	Kit.List(row, 10, true)
	if d.ActivePet == petId then
		Kit.Button(row, "Убрать", T.PanelLight, function()
			fire("Pet", "Unequip")
		end, { Size = UDim2.fromOffset(150, 48), TextSize = 18, TextColor3 = T.Text })
		Kit.Button(row, "💖 Погладить", T.Pink, function()
			fire("Pet", "Pat")
		end, { Size = UDim2.fromOffset(170, 48), TextSize = 18 })
		Kit.Button(row, "✨ Показать всем", T.Pink, function()
			fire("Pet", "Show")
		end, { Size = UDim2.fromOffset(200, 48), TextSize = 18 })
	else
		Kit.Button(row, "🐾 Взять с собой", T.Green, function()
			fire("Pet", "Equip", petId)
		end, { Size = UDim2.fromOffset(200, 48), TextSize = 18 })
	end
	if pet.Level < Pets.MaxLevel then
		Kit.Button(row, "🍓 Покормить", T.Gold, function()
			fire("Pet", "Feed", petId)
		end, { Size = UDim2.fromOffset(180, 48), TextSize = 18 })
	end
	-- Формы
	header(content, "🔮 Формы", 5)
	local forms = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 6 })
	Kit.Grid(forms, Vector2.new(170, 50), 8)
	for i, form in def.Forms do
		local unlocked = pet.Level >= form.Level
		local current = pet.Form == form.Id and pet.Skin == ""
		Kit.Button(forms, (current and "✔ " or "") .. (unlocked and form.Name or ("🔒 ур. " .. form.Level)), unlocked and (form.Glow or def.Shape.Glow) or T.PanelLight, function()
			if unlocked and d.ActivePet == petId then
				fire("Pet", "Form", form.Id)
			elseif unlocked then
				fire("Pet", "Equip", petId)
				task.wait(0.3)
				fire("Pet", "Form", form.Id)
			end
		end, { TextSize = 15, LayoutOrder = i })
	end
	for id, item in Shop.Items do
		if item.Kind == "PetSkin" and item.Pet == petId and d.Cosmetics.Owned[id] then
			Kit.Button(forms, (pet.Skin == id and "✔ " or "") .. item.Name, item.Glow or T.Pink, function()
				if d.ActivePet ~= petId then
					fire("Pet", "Equip", petId)
					task.wait(0.3)
				end
				fire("Pet", "Skin", id)
			end, { TextSize = 13, LayoutOrder = 50 })
		end
	end
end

local function renderCollection(content)
	local d = State.Data
	if selectedPet and d.Pets[selectedPet] then
		renderPetDetail(content, selectedPet)
		return
	end
	Kit.List(content, 10)
	local owned = 0
	for _ in d.Pets do
		owned += 1
	end
	header(content, "Собрано существ: " .. owned .. "/" .. #Pets.Order, 1)
	local grid = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2 })
	Kit.Grid(grid, Vector2.new(166, 220), 10)
	for i, petId in Pets.Order do
		local def = Pets.Get(petId)
		local pet = d.Pets[petId]
		local rarity = Pets.Rarities[def.Rarity]
		local card = Kit.Card(grid, { LayoutOrder = i })
		local stroke = card:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = rarity.Color
			stroke.Transparency = pet and 0.1 or 0.6
		end
		local view = creatureViewport(card, petId, pet and Pets.ResolveForm(petId, pet.Form) or nil, pet == nil, 130)
		view.Position = UDim2.new(0.5, -65, 0, 4)
		Kit.Text(card, pet and def.Name or "???", 18, { Font = T.Title, Position = UDim2.fromOffset(6, 134), Size = UDim2.new(1, -12, 0, 22), TextXAlignment = Enum.TextXAlignment.Center })
		Kit.Text(card, rarity.Label .. (pet and ("  · ур. " .. pet.Level) or ""), 14, { Position = UDim2.fromOffset(6, 156), Size = UDim2.new(1, -12, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = rarity.Color })
		if d.ActivePet == petId then
			Kit.Text(card, "🐾 С тобой", 14, { Position = UDim2.fromOffset(6, 176), Size = UDim2.new(1, -12, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = T.Green })
		elseif not pet then
			Kit.Text(card, "Не найден", 14, { Position = UDim2.fromOffset(6, 176), Size = UDim2.new(1, -12, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = T.Muted })
		end
		if pet then
			Kit.Make("TextButton", card, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5 }).Activated:Connect(function()
				selectedPet = petId
				Kit.Play("Click")
				Kit.Refresh("Collection")
			end)
		end
	end
	header(content, "🐉 Редкие существа мира", 3)
	for id, def in Pets.Discoverables do
		local known = d.Discovered.Creatures[id]
		local card = Kit.Card(content, { LayoutOrder = 4, Size = UDim2.new(1, -10, 0, 70) })
		Kit.Text(card, known and def.Name or "??? — легенды говорят о драконе", 18, { Font = T.Title, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 24) })
		Kit.Text(card, known and def.Description or "Найди секретную пещеру, чтобы открыть запись.", 14, { Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -24, 0, 30), TextColor3 = T.Muted })
	end
end

---------------------------------------------------------------------------
-- Задания и достижения
---------------------------------------------------------------------------
local function questCard(parent, def, progress: number, done: boolean, order: number)
	local card = Kit.Card(parent, { LayoutOrder = order, Size = UDim2.new(1, -10, 0, 84) })
	Kit.Text(card, (done and "✅ " or "") .. def.Title, 18, { Font = T.Title, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -200, 0, 22) })
	Kit.Text(card, def.Description, 14, { Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -200, 0, 32), TextColor3 = T.Muted })
	local r = def.Reward
	local reward = {}
	if r.Coins then
		table.insert(reward, r.Coins .. "🪙")
	end
	if r.Crystals then
		table.insert(reward, r.Crystals .. "💎")
	end
	if r.Xp then
		table.insert(reward, r.Xp .. " XP")
	end
	if r.Pet then
		table.insert(reward, "🐾 " .. Pets.Get(r.Pet).Name)
	end
	Kit.Text(card, table.concat(reward, "  "), 15, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(180, 20), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = T.Gold })
	Kit.Text(card, math.min(progress, def.Target) .. "/" .. def.Target, 15, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 32), Size = UDim2.fromOffset(180, 20), TextXAlignment = Enum.TextXAlignment.Right })
	local holder = Kit.Make("Frame", card, { Position = UDim2.new(0, 12, 1, -16), Size = UDim2.new(1, -24, 0, 8), BackgroundTransparency = 1 })
	Kit.ProgressBar(holder, done and 1 or progress / def.Target, done and T.Green or T.Accent, 8)
end

local function renderQuests(content)
	local d = State.Data
	Kit.List(content, 8)
	header(content, "📖 Сюжет", 1)
	local story = Quests.Story[d.Story.Index]
	if story then
		questCard(content, story, d.Story.Progress, false, 2)
	else
		Kit.Text(content, "Весь сюжет первого мира пройден! 🎉", 18, { LayoutOrder = 2 })
	end
	local daily = {}
	for _, def in Quests.DailyPool do
		daily[def.Id] = def
	end
	header(content, "☀️ Ежедневные (обновятся завтра)", 3)
	for i, entry in d.Daily.Quests do
		if daily[entry.Id] then
			questCard(content, daily[entry.Id], entry.Progress, entry.Done, 3 + i)
		end
	end
	local weekly = {}
	for _, def in Quests.WeeklyPool do
		weekly[def.Id] = def
	end
	header(content, "📅 Недельные испытания", 10)
	for i, entry in d.Weekly.Quests do
		if weekly[entry.Id] then
			questCard(content, weekly[entry.Id], entry.Progress, entry.Done, 10 + i)
		end
	end
	header(content, "🏅 Достижения", 20)
	for i, def in Achievements.List do
		local fakeDef = { Title = def.Icon .. " " .. def.Title, Description = def.Description, Target = def.Target, Reward = def.Reward }
		questCard(content, fakeDef, d.Stats[def.Stat] or 0, d.Achievements[def.Id] == true, 20 + i)
	end
	header(content, "🎁 Награда дня: день " .. ((d.DailyReward.Streak % #GameConfig.DailyRewards) + 1) .. " из 7 — забери у машины подарков в лобби", 40)
end

---------------------------------------------------------------------------
-- Карта мира
---------------------------------------------------------------------------
local mapDot
local mapConnection
local function renderMap(content)
	local d = State.Data
	local area = Kit.Make("Frame", content, { Size = UDim2.fromOffset(700, 420), BackgroundColor3 = Color3.fromRGB(220, 235, 250), BackgroundTransparency = 0.15 })
	Kit.Corner(area, 16)
	Kit.Gradient(area, Color3.fromRGB(240, 248, 255), Color3.fromRGB(170, 200, 235), 90)
	-- Мир: x от -330 до 330, z от -420 до 140
	local function toMap(offset: Vector3): UDim2
		local u = (offset.X + 330) / 660
		local v = (offset.Z + 420) / 560
		return UDim2.fromScale(u, v)
	end
	for _, zoneId in Zones.Order do
		local zone = Zones.List[zoneId]
		local known = d.Discovered.Zones[zoneId]
		local size = math.max(70, zone.Radius * 0.9)
		local circle = Kit.Make("Frame", area, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = toMap(zone.Offset),
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = known and zone.MapColor or Color3.fromRGB(120, 130, 160),
			BackgroundTransparency = known and 0.15 or 0.5,
		})
		Kit.Corner(circle, size)
		Kit.Stroke(circle, Color3.fromRGB(30, 40, 80), 2, 0.3)
		Kit.Text(circle, known and zone.LocalName or (zone.Secret and "???" or "Не открыто"), 15, { Font = T.Title, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 20, 0, 40), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(20, 30, 70) })
	end
	local portal = Kit.Text(area, "🏠", 26, { AnchorPoint = Vector2.new(0.5, 0.5), Position = toMap(Vector3.new(0, 0, 70)), Size = UDim2.fromOffset(30, 30), TextXAlignment = Enum.TextXAlignment.Center })
	portal.ZIndex = 3
	mapDot = Kit.Text(area, "📍", 28, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(30, 30), TextXAlignment = Enum.TextXAlignment.Center, Visible = false, ZIndex = 4 })
	Kit.Text(content, State.Expedition and "📍 — это ты. 🏠 — портал домой." or "Карта ледяного мира. Отправляйся в экспедицию через терминал у холодильника!", 16, { Position = UDim2.fromOffset(0, 428), TextColor3 = T.Muted })
	if mapConnection then
		mapConnection:Disconnect()
	end
	mapConnection = RunService.Heartbeat:Connect(function()
		if not Kit.IsOpen("Map") then
			mapConnection:Disconnect()
			mapConnection = nil
			return
		end
		local info = State.Expedition
		local character = localPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if info and info.Origin and root then
			mapDot.Visible = true
			mapDot.Position = toMap(root.Position - info.Origin)
		else
			mapDot.Visible = false
		end
	end)
end

---------------------------------------------------------------------------
-- Магазин
---------------------------------------------------------------------------
local KIND_TITLES = { Trail = "🌈 Следы", PetSkin = "🎨 Образы питомцев", Decor = "🏠 Украшения базы", Emote = "😀 Эмоции" }
local function renderShop(content)
	local d = State.Data
	Kit.List(content, 8)
	Kit.Text(content, "Только косметика — всё главное в игре можно получить бесплатно. 🪙 " .. d.Coins .. "   💎 " .. d.Crystals, 16, { LayoutOrder = 0, TextColor3 = T.Muted })
	local order = 1
	for _, kind in { "Trail", "PetSkin", "Decor", "Emote" } do
		header(content, KIND_TITLES[kind], order)
		order += 1
		local grid = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order })
		order += 1
		Kit.Grid(grid, Vector2.new(220, 130), 10)
		for i, id in Shop.Order do
			local item = Shop.Items[id]
			if item.Kind == kind then
				local owned = d.Cosmetics.Owned[id]
				local card = Kit.Card(grid, { LayoutOrder = i })
				Kit.Icon(card, item.Icon or "✨", 40, item.Color or item.Glow or T.Pink).Position = UDim2.fromOffset(10, 10)
				Kit.Text(card, item.Name, 16, { Font = T.Title, Position = UDim2.fromOffset(58, 8), Size = UDim2.new(1, -64, 0, 40) })
				local locked = item.RequiredLevel and d.Level < item.RequiredLevel
				local status = owned and "✔ Есть" or (item.GamePass and "Game Pass «Друг Бюро»" or (locked and ("🔒 Ур. " .. item.RequiredLevel) or priceText(item.Price)))
				Kit.Text(card, status, 15, { Position = UDim2.fromOffset(10, 56), Size = UDim2.new(1, -20, 0, 20), TextColor3 = owned and T.Green or T.Gold })
				if owned and kind == "Trail" then
					local equipped = d.Cosmetics.Trail == id
					Kit.Button(card, equipped and "Снять" or "Надеть", equipped and T.PanelLight or T.Accent, function()
						fire("Shop", "EquipTrail", equipped and "" or id)
					end, { Position = UDim2.new(0, 10, 1, -46), Size = UDim2.new(1, -20, 0, 38), TextSize = 16 })
				elseif not owned and item.Price and not locked then
					Kit.Button(card, "Купить", T.Gold, function()
						fire("Shop", "Buy", id)
					end, { Position = UDim2.new(0, 10, 1, -46), Size = UDim2.new(1, -20, 0, 38), TextSize = 16 })
				elseif not owned and item.GamePass and (GameConfig.Monetization.GamePasses[item.GamePass] or 0) > 0 then
					Kit.Button(card, "Поддержать (Robux)", T.Green, function()
						fire("BuyRobux", item.GamePass)
					end, { Position = UDim2.new(0, 10, 1, -46), Size = UDim2.new(1, -20, 0, 38), TextSize = 15 })
				end
			end
		end
	end
	if (GameConfig.Monetization.DeveloperProducts.LobbyFireworks or 0) > 0 then
		header(content, "🎆 Для всех", order)
		Kit.Button(content, "Салют в лобби (Robux)", T.Pink, function()
			fire("BuyRobux", "LobbyFireworks")
		end, { Size = UDim2.fromOffset(280, 46), TextSize = 17, LayoutOrder = order + 1 })
	end
end

---------------------------------------------------------------------------
-- Мастерская (улучшения)
---------------------------------------------------------------------------
local function describe(toolId: string, data): string
	if toolId == "Scanner" then
		return "Радиус " .. data.Radius .. " м" .. (data.ShowsRare and " · редкие" or "") .. (data.ShowsSecrets and " · секреты" or "")
	elseif toolId == "Lantern" then
		return "Свет " .. data.Range .. " м" .. (data.RevealsUnderIce and " · видит подо льдом" or "")
	elseif toolId == "Extractor" then
		return "Добыча ×" .. data.Yield .. " · " .. data.HoldSeconds .. " с · прочность " .. data.Hardness
	else
		return "Дальность " .. data.Range .. " м" .. (data.FindsSecrets and " · секреты" or "") .. (data.FindsDragonCave and " · драконья пещера" or "")
	end
end

local function renderUpgrades(content)
	local d = State.Data
	Kit.List(content, 10)
	Kit.Text(content, "Улучшения реально меняют игру: дальше видишь, быстрее добываешь, находишь секреты.", 16, { LayoutOrder = 0, TextColor3 = T.Muted })
	for i, toolId in Tools.Order do
		local def = Tools.List[toolId]
		local level = d.Tools[toolId]
		local current = def.Levels[level]
		local nextData = def.Levels[level + 1]
		local card = Kit.Card(content, { LayoutOrder = i, Size = UDim2.new(1, -10, 0, 120) })
		Kit.Text(card, def.Name .. "  · ур. " .. level .. "/" .. #def.Levels, 20, { Font = T.Title, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -230, 0, 24) })
		Kit.Text(card, "Сейчас: " .. describe(toolId, current), 15, { Position = UDim2.fromOffset(14, 36), Size = UDim2.new(1, -230, 0, 20), TextColor3 = T.Accent })
		if nextData then
			Kit.Text(card, "Далее: " .. describe(toolId, nextData), 15, { Position = UDim2.fromOffset(14, 58), Size = UDim2.new(1, -230, 0, 20), TextColor3 = T.Green })
			local locked = d.Level < nextData.RequiredLevel
			Kit.Text(card, locked and ("🔒 Нужен уровень " .. nextData.RequiredLevel) or ("Цена: " .. priceText(nextData.Cost)), 15, { Position = UDim2.fromOffset(14, 82), Size = UDim2.new(1, -230, 0, 20), TextColor3 = T.Gold })
			if not locked then
				Kit.Button(card, "🔧 Улучшить", T.Gold, function()
					fire("UpgradeTool", toolId)
				end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(190, 52), TextSize = 18 })
			end
		else
			Kit.Text(card, "⭐ Максимальный уровень!", 16, { Position = UDim2.fromOffset(14, 62), Size = UDim2.new(1, -230, 0, 20), TextColor3 = T.Gold })
		end
	end
end

---------------------------------------------------------------------------
-- Профиль
---------------------------------------------------------------------------
local function renderProfile(content)
	local d = State.Data
	Kit.List(content, 10)
	local top = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 110), BackgroundTransparency = 1, LayoutOrder = 1 })
	avatar(top, localPlayer.UserId, 100)
	Kit.Text(top, localPlayer.DisplayName, 30, { Font = T.Title, Position = UDim2.fromOffset(116, 8), Size = UDim2.new(1, -120, 0, 36) })
	Kit.Text(top, Levels.TitleFor(d.Level) .. " · уровень " .. d.Level, 20, { Position = UDim2.fromOffset(116, 48), Size = UDim2.new(1, -120, 0, 24), TextColor3 = T.Gold })
	local pets, zones, achievements, secrets = 0, 0, 0, 0
	for _ in d.Pets do
		pets += 1
	end
	for _ in d.Discovered.Zones do
		zones += 1
	end
	for _ in d.Achievements do
		achievements += 1
	end
	for _ in d.Secrets do
		secrets += 1
	end
	local stats = {
		{ "🧊 Экспедиций завершено", d.Stats.ExpeditionComplete or 0 },
		{ "🐾 Существ в коллекции", pets .. "/" .. #Pets.Order },
		{ "🗺️ Зон открыто", zones .. "/" .. #Zones.Order },
		{ "🧩 Загадок решено", d.Stats["PuzzleSolved:Any"] or 0 },
		{ "📡 Аномалий найдено", d.Stats.Scan or 0 },
		{ "🤝 Помощь друзьям", d.Stats.HelpPlayer or 0 },
		{ "🏅 Достижения", achievements .. "/" .. #Achievements.List },
		{ "🤫 Секреты", secrets },
	}
	local grid = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2 })
	Kit.Grid(grid, Vector2.new(340, 52), 10)
	for i, s in stats do
		local card = Kit.Card(grid, { LayoutOrder = i })
		Kit.Text(card, s[1], 17, { Position = UDim2.fromOffset(12, 14), Size = UDim2.new(1, -90, 0, 24) })
		Kit.Text(card, tostring(s[2]), 20, { Font = T.Title, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(80, 26), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = T.Accent })
	end
end

---------------------------------------------------------------------------
-- Настройки
---------------------------------------------------------------------------
local function renderSettings(content)
	local s = table.clone(State.Data.Settings)
	Kit.List(content, 12)
	local function slider(label: string, key: string, order: number)
		local row = Kit.Card(content, { LayoutOrder = order, Size = UDim2.new(1, -10, 0, 64) })
		Kit.Text(row, label .. ": " .. math.floor(s[key] * 100 + 0.5) .. "%", 20, { Position = UDim2.fromOffset(14, 18), Size = UDim2.new(1, -260, 0, 26) })
		for i, delta in { -0.1, 0.1 } do
			Kit.Button(row, delta < 0 and "−" or "+", T.Accent, function()
				s[key] = math.clamp(math.floor((s[key] + delta) * 10 + 0.5) / 10, 0, 1)
				fire("Settings", { [key] = s[key] })
				State.Data.Settings[key] = s[key]
				State.Emit("Settings", State.Data.Settings)
				Kit.Refresh("Settings")
			end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14 - (2 - i) * 70, 0.5, 0), Size = UDim2.fromOffset(60, 48), TextSize = 28 })
		end
	end
	local function toggle(label: string, key: string, order: number)
		local row = Kit.Card(content, { LayoutOrder = order, Size = UDim2.new(1, -10, 0, 64) })
		Kit.Text(row, label, 20, { Position = UDim2.fromOffset(14, 18), Size = UDim2.new(1, -200, 0, 26) })
		Kit.Button(row, s[key] and "Вкл" or "Выкл", s[key] and T.Green or T.PanelLight, function()
			s[key] = not s[key]
			fire("Settings", { [key] = s[key] })
			State.Data.Settings[key] = s[key]
			State.Emit("Settings", State.Data.Settings)
			Kit.Refresh("Settings")
		end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(130, 48), TextSize = 18 })
	end
	slider("🎵 Музыка", "Music", 1)
	slider("🔊 Звуки", "Sfx", 2)
	toggle("📱 Упрощённая графика (для слабых устройств)", "LowGraphics", 3)
	toggle("📳 Тряска камеры", "CameraShake", 4)
	if Menus.ReplayIntro and not State.Expedition then
		Kit.Button(content, "🎬 Посмотреть вступление ещё раз", T.PanelLight, function()
			Kit.Close()
			Menus.ReplayIntro()
		end, { Size = UDim2.fromOffset(360, 48), TextSize = 18, LayoutOrder = 5, TextColor3 = T.Text })
	end
	Kit.Text(content, "Версия " .. GameConfig.Version .. " · Бюро невозможных находок", 14, { LayoutOrder = 10, TextColor3 = T.Muted })
end

---------------------------------------------------------------------------
-- Личная база
---------------------------------------------------------------------------
local function renderBase(content)
	local d = State.Data
	Kit.List(content, 10)
	if State.Expedition then
		Kit.Text(content, "Базы находятся в лобби Бюро. Вернись из экспедиции, чтобы их посетить.", 18, { LayoutOrder = 1 })
		return
	end
	Kit.Button(content, "🏠 Перенестись на свою базу", T.Accent, function()
		fire("Base", "Home")
		Kit.Close()
	end, { Size = UDim2.fromOffset(320, 48), TextSize = 18, LayoutOrder = 1 })
	header(content, "Украшения (" .. Shop.BaseDecorSlots .. " мест)", 2)
	local ownedDecor = {}
	for _, id in Shop.Order do
		if Shop.Items[id].Kind == "Decor" and d.Cosmetics.Owned[id] then
			table.insert(ownedDecor, id)
		end
	end
	if #ownedDecor == 0 then
		Kit.Text(content, "Купи украшения в магазине Бюро, чтобы обустроить базу.", 16, { LayoutOrder = 3, TextColor3 = T.Muted })
	end
	for slot = 1, Shop.BaseDecorSlots do
		local current = d.Base.Decor[tostring(slot)]
		local card = Kit.Card(content, { LayoutOrder = 3 + slot, Size = UDim2.new(1, -10, 0, 56) })
		Kit.Text(card, "Место " .. slot .. ": " .. (current and Shop.Items[current] and Shop.Items[current].Name or "пусто"), 18, { Position = UDim2.fromOffset(14, 14), Size = UDim2.new(1, -300, 0, 26) })
		if #ownedDecor > 0 then
			Kit.Button(card, "Сменить ▶", T.Accent, function()
				local index = table.find(ownedDecor, current or "") or 0
				local nextId = ownedDecor[index + 1]
				if nextId then
					fire("Base", "Place", tostring(slot), nextId)
				else
					fire("Base", "Clear", tostring(slot))
				end
			end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -150, 0.5, 0), Size = UDim2.fromOffset(130, 42), TextSize = 16 })
		end
		if current then
			Kit.Button(card, "Убрать", T.PanelLight, function()
				fire("Base", "Clear", tostring(slot))
			end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(126, 42), TextSize = 16, TextColor3 = T.Text })
		end
	end
	header(content, "👀 Базы других игроков", 20)
	local list = Kit.Make("Frame", content, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 21 })
	Kit.Grid(list, Vector2.new(220, 48), 8)
	task.spawn(function()
		for _, info in query("Bases") or {} do
			if info.UserId ~= localPlayer.UserId then
				Kit.Button(list, "В гости: " .. info.Name, T.Pink, function()
					fire("Base", "Visit", tostring(info.UserId))
					Kit.Close()
				end, { TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd })
			end
		end
	end)
end

---------------------------------------------------------------------------
function Menus.Init()
	Kit.Window("Expedition", "Терминал экспедиций", "🧊", renderExpedition, Vector2.new(760, 560))
	Kit.Window("Inventory", "Сумка исследователя", "🎒", renderInventory)
	Kit.Window("Collection", "Коллекция существ", "🐾", renderCollection, Vector2.new(780, 560))
	Kit.Window("Quests", "Задания и достижения", "📜", renderQuests, Vector2.new(780, 560))
	Kit.Window("Map", "Карта: Inside the Fridge", "🗺️", renderMap, Vector2.new(740, 540))
	Kit.Window("Shop", "Магазин Бюро", "🛍️", renderShop, Vector2.new(780, 560))
	Kit.Window("Upgrades", "Мастерская Болта", "🔧", renderUpgrades, Vector2.new(780, 560))
	Kit.Window("Profile", "Профиль исследователя", "👤", renderProfile)
	Kit.Window("Settings", "Настройки", "⚙️", renderSettings)
	Kit.Window("Base", "Моя база", "🏠", renderBase)

	-- Обновляем открытое окно при изменении данных
	State.OnChange("*", function(key)
		if key == "Team" and Kit.IsOpen("Expedition") then
			Kit.Refresh("Expedition")
		elseif key ~= "Stats" and key ~= "Xp" and Kit.Current and not Kit.IsOpen("Map") and not Kit.IsOpen("Settings") then
			Kit.Refresh()
		end
	end)
	-- Команда создана — открываем терминал, чтобы было видно состав
	State.OnChange("Team", function(team)
		if team and not Kit.Current then
			Kit.Open("Expedition")
		end
	end)
	State.OnChange("Expedition", function(info)
		if info and Kit.IsOpen("Expedition") then
			Kit.Close()
		end
	end)
end

Menus.Open = Kit.Open
return Menus
