--[[
	LobbyBuilder — штаб-квартира Бюро невозможных находок.

	План (вид сверху, Z растёт к игроку на спавне):
	                  [Сцена питомцев]
	   [Галерея]        [ХОЛОДИЛЬНИК]        [Лидеры]
	   [Мастерская]      [Терминал]          [Магазин]
	        [Награды]                 [Доска заданий]
	                [Доктор Нора]  [Спавн]
	   ======== Жилой отсек: 8 личных баз ========

	Всё, к чему можно подойти, помечено ProximityPrompt с атрибутом:
	  OpenUI = "Expedition" | "Shop" | "Upgrades" | "Collection" | "Quests" | "Base"
	  Action = "ClaimDaily" | "SellAll" | "ShowPet" | "Talk" | "Secret"
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pets = require(Shared.Config.Pets)
local GameConfig = require(Shared.Config.GameConfig)
local CreatureModel = require(Shared.Logic.CreatureModel)

local LobbyBuilder = {}

local C = {
	Floor = Color3.fromRGB(58, 62, 92),
	FloorInlay = Color3.fromRGB(205, 175, 120),
	Wall = Color3.fromRGB(42, 48, 78),
	WallTrim = Color3.fromRGB(190, 160, 105),
	Wood = Color3.fromRGB(120, 78, 48),
	Brass = Color3.fromRGB(214, 172, 92),
	Ice = Color3.fromRGB(150, 225, 255),
	Neon = Color3.fromRGB(90, 220, 255),
	Pink = Color3.fromRGB(255, 120, 200),
	Fridge = Color3.fromRGB(238, 232, 214),
	Chrome = Color3.fromRGB(215, 220, 228),
	Dark = Color3.fromRGB(25, 30, 50),
}

local function prompt(part, text, object, attrs, hold, distance)
	local p = Build.Prompt(part, text, object, hold, distance)
	for k, v in attrs do
		p:SetAttribute(k, v)
	end
	return p
end

---------------------------------------------------------------------------
-- NPC сотрудники Бюро: настоящие R15-аватары из HumanoidDescription
---------------------------------------------------------------------------
local function makeNpc(parent, name: string, title: string, cf: CFrame, skin: Color3, shirt: Color3, pants: Color3)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = skin
	description.LeftArmColor = shirt
	description.RightArmColor = shirt
	description.TorsoColor = shirt
	description.LeftLegColor = pants
	description.RightLegColor = pants
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		ok, model = pcall(function()
			return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
		end)
	end
	local root
	if ok and model then
		model.Name = name
		model:PivotTo(cf)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		model.Parent = parent
		root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	else
		-- Запасной вариант: стилизованная фигура из деталей
		model = Build.Model(parent, name)
		Build.Part(model, { Size = Vector3.new(2, 2.4, 1.2), CFrame = cf * CFrame.new(0, 0.2, 0), Color = shirt, Material = Enum.Material.Fabric })
		Build.Ball(model, (cf * CFrame.new(0, 2.1, 0)).Position, 1.6, skin, Enum.Material.SmoothPlastic)
		root = Build.Part(model, { Size = Vector3.new(2, 2, 1), CFrame = cf * CFrame.new(0, -1.9, 0), Color = pants, Material = Enum.Material.Fabric })
	end
	-- Лабораторный халат / знак отличия
	local badge = Build.Part(model, { Size = Vector3.new(0.5, 0.5, 0.1), CFrame = cf * CFrame.new(0.45, 0.9, -0.62), Color = C.Neon, Material = Enum.Material.Neon, CanCollide = false })
	Build.Pulse(badge, 2)
	Build.Label(root, name .. "\n<font size=\"14\">" .. title .. "</font>", Color3.fromRGB(255, 240, 200), 4.2, 7).TextLabel.RichText = true
	model:SetAttribute("NpcName", name)
	CollectionService:AddTag(model, "Npc")
	return model, root
end

---------------------------------------------------------------------------
-- Холодильник-портал
---------------------------------------------------------------------------
local function buildFridge(parent, base: CFrame)
	local fridge = Build.Model(parent, "FridgePortal")
	local W, H, D = 18, 30, 13
	-- Пьедестал с медными кольцами
	Build.Pillar(fridge, base.Position + Vector3.new(0, 0, 0), 1.5, 40, C.Dark, Enum.Material.Slate)
	local ring = Build.Pillar(fridge, base.Position + Vector3.new(0, 1.5, 0), 0.3, 36, C.Neon, Enum.Material.Neon, { CanCollide = false })
	Build.Pulse(ring, 0.8)
	Build.Pillar(fridge, base.Position + Vector3.new(0, 1.5, 0), 0.6, 30, C.Brass, Enum.Material.Metal)
	-- Корпус
	local body = Build.Part(fridge, { Name = "Body", Size = Vector3.new(W, H - 4, D), CFrame = base * CFrame.new(0, 2.1 + (H - 4) / 2, 0), Color = C.Fridge, Material = Enum.Material.SmoothPlastic, Reflectance = 0.04 })
	-- Скруглённый верх (лежащий цилиндр)
	Build.Part(fridge, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(D, W, W * 0.5), CFrame = base * CFrame.new(0, 2.1 + H - 4, 0) * CFrame.Angles(0, math.rad(90), 0), Color = C.Fridge, Material = Enum.Material.SmoothPlastic })
	-- Ножки
	for _, x in { -W / 2 + 1.5, W / 2 - 1.5 } do
		for _, z in { -D / 2 + 1.5, D / 2 - 1.5 } do
			Build.Pillar(fridge, (base * CFrame.new(x, 1.5, z)).Position, 0.8, 1.6, C.Chrome, Enum.Material.Metal)
		end
	end
	-- Двери: верхняя (морозилка) и нижняя, щель между ними светится
	local front = base * CFrame.new(0, 0, D / 2)
	local freezer = Build.Part(fridge, { Name = "FreezerDoor", Size = Vector3.new(W - 0.6, 8, 0.8), CFrame = front * CFrame.new(0, 2.1 + H - 9, 0.4), Color = C.Fridge, Material = Enum.Material.SmoothPlastic })
	local door = Build.Part(fridge, { Name = "MainDoor", Size = Vector3.new(W - 0.6, H - 14, 0.8), CFrame = front * CFrame.new(0, 2.1 + (H - 14) / 2 + 0.5, 0.4), Color = C.Fridge, Material = Enum.Material.SmoothPlastic })
	local seam = Build.Part(fridge, { Name = "PortalSeam", Size = Vector3.new(W - 1, 0.35, 0.3), CFrame = front * CFrame.new(0, 2.1 + H - 13.4, 0.95), Color = C.Neon, Material = Enum.Material.Neon, CanCollide = false })
	Build.Pulse(seam, 1.6)
	local doorSeam = Build.Part(fridge, { Name = "DoorGlow", Size = Vector3.new(0.3, H - 15, 0.3), CFrame = front * CFrame.new(-W / 2 + 0.8, 2.1 + (H - 14) / 2 + 0.5, 0.95), Color = C.Neon, Material = Enum.Material.Neon, CanCollide = false })
	Build.Pulse(doorSeam, 1.6)
	Build.Light(seam, C.Neon, 26, 3, true)
	-- Хромированные ручки
	for _, info in { { freezer, 2.5 }, { door, 5 } } do
		local d, len = info[1], info[2]
		local handle = Build.Part(fridge, { Size = Vector3.new(0.7, len, 0.7), CFrame = d.CFrame * CFrame.new(W / 2 - 2, 0, 0.9), Color = C.Chrome, Material = Enum.Material.Metal, Reflectance = 0.4 })
		for _, y in { -len / 2 + 0.3, len / 2 - 0.3 } do
			Build.Part(fridge, { Size = Vector3.new(0.5, 0.5, 0.8), CFrame = handle.CFrame * CFrame.new(0, y, -0.55), Color = C.Chrome, Material = Enum.Material.Metal })
		end
	end
	-- Эмблема
	local plate = Build.Part(fridge, { Name = "Logo", Size = Vector3.new(8, 1.6, 0.2), CFrame = freezer.CFrame * CFrame.new(0, 1.5, 0.5), Color = C.Brass, Material = Enum.Material.Metal })
	local logoGui = Instance.new("SurfaceGui")
	logoGui.Face = Enum.NormalId.Front
	logoGui.LightInfluence = 0
	local logoText = Instance.new("TextLabel")
	logoText.Size = UDim2.fromScale(1, 1)
	logoText.BackgroundTransparency = 1
	logoText.Font = Enum.Font.Fondamento
	logoText.TextScaled = true
	logoText.TextColor3 = Color3.fromRGB(80, 50, 20)
	logoText.Text = "FROSTMASTER · 1957"
	logoText.Parent = logoGui
	logoGui.Parent = plate
	-- Иней и вихрь у основания
	local mist = Build.Part(fridge, { Name = "Mist", Size = Vector3.new(W, 1, 4), CFrame = front * CFrame.new(0, 2.5, 3), Transparency = 1, CanCollide = false })
	Build.Particles(mist, "Mist", Color3.fromRGB(200, 240, 255), 3)
	Build.Particles(seam, "Sparkle", C.Ice, 10)
	-- Магниты-наклейки (детали "обычного" холодильника)
	local magnets = { { -5, 3, C.Pink }, { -3, -1, Color3.fromRGB(255, 220, 90) }, { 4, -4, Color3.fromRGB(120, 255, 170) } }
	for _, m in magnets do
		Build.Part(fridge, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 1.4, 1.4), CFrame = door.CFrame * CFrame.new(m[1], m[2], 0.5) * CFrame.Angles(0, math.rad(90), 0), Color = m[3], Material = Enum.Material.SmoothPlastic })
	end
	-- Ледяные кристаллы, прорастающие из щелей
	for i = 1, 7 do
		local angle = (i / 7) * math.pi * 2
		local p = base * CFrame.new(math.cos(angle) * 14, 2.5, math.sin(angle) * 14)
		local crystal = Build.Part(fridge, { Size = Vector3.new(1.4, 4 + (i % 3) * 1.5, 1.4), CFrame = p * CFrame.Angles(math.rad(10 + i * 3), angle, math.rad(15)), Color = C.Ice, Material = Enum.Material.Glass, Transparency = 0.15, Reflectance = 0.15 })
		Build.Light(crystal, C.Ice, 8, 1)
	end
	fridge.PrimaryPart = body
	CollectionService:AddTag(fridge, "Fridge")
	return fridge, door
end

---------------------------------------------------------------------------
-- Зал
---------------------------------------------------------------------------
local function buildHall(parent, o: Vector3)
	local hall = Build.Model(parent, "Hall")
	-- Пол: тёмный мрамор с латунными кольцами-инкрустациями
	Build.Part(hall, { Name = "Floor", Size = Vector3.new(260, 2, 260), CFrame = CFrame.new(o + Vector3.new(0, -1, 10)), Color = C.Floor, Material = Enum.Material.Marble })
	for i, r in { 34, 52, 74 } do
		Build.Part(hall, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, r * 2, r * 2), CFrame = CFrame.new(o + Vector3.new(0, 0.02 * i, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = i == 2 and C.Neon or C.FloorInlay, Material = i == 2 and Enum.Material.Neon or Enum.Material.Metal, CanCollide = false, Transparency = i == 2 and 0.6 or 0 })
	end
	-- Стены с колоннами
	local wallH = 46
	local walls = {
		{ Vector3.new(0, wallH / 2, -120), Vector3.new(260, wallH, 4) },
		{ Vector3.new(-130, wallH / 2, 10), Vector3.new(4, wallH, 260) },
		{ Vector3.new(130, wallH / 2, 10), Vector3.new(4, wallH, 260) },
		{ Vector3.new(0, wallH / 2, 140), Vector3.new(260, wallH, 4) },
	}
	for _, w in walls do
		Build.Part(hall, { Size = w[2], CFrame = CFrame.new(o + w[1]), Color = C.Wall, Material = Enum.Material.Plaster })
		-- Латунный плинтус и неоновая полоса
		Build.Part(hall, { Size = Vector3.new(w[2].X + 0.4, 1.2, w[2].Z + 0.4), CFrame = CFrame.new(o + Vector3.new(w[1].X, 0.6, w[1].Z)), Color = C.WallTrim, Material = Enum.Material.Metal })
		local strip = Build.Part(hall, { Size = Vector3.new(w[2].X + 0.2, 0.4, w[2].Z + 0.2), CFrame = CFrame.new(o + Vector3.new(w[1].X, 14, w[1].Z)), Color = C.Neon, Material = Enum.Material.Neon, CanCollide = false })
		Build.Pulse(strip, 0.3)
	end
	-- Колонны с кольцами света
	for _, x in { -110, -70, 70, 110 } do
		for _, z in { -95, -30, 40 } do
			local pos = o + Vector3.new(x, 0, z)
			Build.Pillar(hall, pos, wallH, 6, C.Wall:Lerp(Color3.new(1, 1, 1), 0.08), Enum.Material.Marble)
			Build.Pillar(hall, pos, 1.6, 7.5, C.Brass, Enum.Material.Metal)
			local band = Build.Pillar(hall, pos + Vector3.new(0, 18, 0), 0.6, 6.6, C.Neon, Enum.Material.Neon, { CanCollide = false })
			Build.Light(band, C.Neon, 16, 0.8)
		end
	end
	-- Стеклянный купол-потолок с "звёздами"
	local roof = Build.Part(hall, { Name = "GlassRoof", Size = Vector3.new(260, 1, 260), CFrame = CFrame.new(o + Vector3.new(0, wallH, 10)), Color = Color3.fromRGB(90, 120, 190), Material = Enum.Material.Glass, Transparency = 0.6 })
	roof.CastShadow = false
	for i = 1, 8 do
		local beam = Build.Part(hall, { Size = Vector3.new(2, 2, 260), CFrame = CFrame.new(o + Vector3.new(-130 + i * 29, wallH - 1, 10)), Color = C.Brass, Material = Enum.Material.Metal })
		beam.CastShadow = false
	end
	-- Подвесные лампы
	for _, p in { Vector3.new(-40, 30, 30), Vector3.new(40, 30, 30), Vector3.new(-40, 30, -40), Vector3.new(40, 30, -40), Vector3.new(0, 34, 60) } do
		Build.Part(hall, { Size = Vector3.new(0.3, wallH - p.Y, 0.3), CFrame = CFrame.new(o + p + Vector3.new(0, (wallH - p.Y) / 2, 0)), Color = C.Dark, Material = Enum.Material.Metal, CanCollide = false })
		local lamp = Build.Ball(hall, o + p, 3, Color3.fromRGB(255, 225, 170), Enum.Material.Neon, { CanCollide = false })
		Build.Light(lamp, Color3.fromRGB(255, 215, 160), 40, 1.6, true)
	end
	-- Трубы с текущей энергией вдоль северной стены
	for i = 0, 3 do
		local pipe = Build.Part(hall, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(240, 2.4, 2.4), CFrame = CFrame.new(o + Vector3.new(0, 22 + i * 4, -117)), Color = C.Brass, Material = Enum.Material.Metal })
		pipe.CastShadow = false
		local energy = Build.Part(hall, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(240, 0.6, 0.6), CFrame = CFrame.new(o + Vector3.new(0, 22 + i * 4, -115.6)), Color = i % 2 == 0 and C.Neon or C.Pink, Material = Enum.Material.Neon, CanCollide = false })
		Build.Pulse(energy, 1 + i * 0.3)
	end
	return hall
end

---------------------------------------------------------------------------
-- Информационная панель
---------------------------------------------------------------------------
local function infoPanel(parent, cf: CFrame, title: string, lines: { string })
	local stand = Build.Part(parent, { Size = Vector3.new(0.6, 5, 0.6), CFrame = cf * CFrame.new(0, 2.5, 0), Color = C.Brass, Material = Enum.Material.Metal })
	local panel = Build.Part(parent, { Size = Vector3.new(8, 5, 0.3), CFrame = cf * CFrame.new(0, 6.5, 0) * CFrame.Angles(math.rad(-10), 0, 0), Color = C.Dark, Material = Enum.Material.Glass })
	local _, rows = Build.Screen(panel, Enum.NormalId.Front, title)
	for i, line in lines do
		local label = Instance.new("TextLabel")
		label.LayoutOrder = i
		label.Size = UDim2.new(1, 0, 0, 30)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.BuilderSansBold
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = Color3.fromRGB(230, 240, 255)
		label.Text = line
		label.Parent = rows
	end
	return stand
end

---------------------------------------------------------------------------
-- Главная функция
---------------------------------------------------------------------------
function LobbyBuilder.Build(parent: Instance)
	local o = GameConfig.Lobby.Origin
	local lobby = Build.Folder(parent, "Lobby")
	buildHall(lobby, o)
	local result = { Prompts = {}, Plots = {}, Npcs = {} }

	-- Холодильник в центре
	local fridge, fridgeDoor = buildFridge(lobby, CFrame.new(o))
	result.Fridge = fridge
	result.FridgeDoor = fridgeDoor

	-- Спавн
	local spawnPos = o + GameConfig.Lobby.SpawnOffset
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = Vector3.new(14, 1, 14)
	spawn.CFrame = CFrame.lookAt(spawnPos - Vector3.new(0, 3.5, 0), o + Vector3.new(0, spawnPos.Y - 3.5, 0))
	spawn.Anchored = true
	spawn.Color = C.Neon
	spawn.Material = Enum.Material.Neon
	spawn.Transparency = 0.5
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = lobby
	result.Spawn = CFrame.lookAt(spawnPos, o + Vector3.new(0, spawnPos.Y, 0))

	-- Терминал экспедиций
	local terminal = Build.Model(lobby, "ExpeditionTerminal")
	local tBase = CFrame.new(o + Vector3.new(0, 0, 30)) * CFrame.Angles(0, math.rad(180), 0)
	local console = Build.Part(terminal, { Name = "Console", Size = Vector3.new(10, 3.5, 4), CFrame = tBase * CFrame.new(0, 1.75, 0), Color = C.Wall, Material = Enum.Material.Metal })
	Build.Part(terminal, { Size = Vector3.new(10.4, 0.4, 4.4), CFrame = tBase * CFrame.new(0, 3.6, 0), Color = C.Brass, Material = Enum.Material.Metal })
	local screen = Build.Part(terminal, { Name = "Screen", Size = Vector3.new(8, 4.5, 0.3), CFrame = tBase * CFrame.new(0, 6.2, 1) * CFrame.Angles(math.rad(-20), math.rad(180), 0), Color = C.Dark, Material = Enum.Material.Glass })
	local _, tRows = Build.Screen(screen, Enum.NormalId.Front, "ЭКСПЕДИЦИИ")
	local tText = Instance.new("TextLabel")
	tText.Size = UDim2.new(1, 0, 0, 120)
	tText.BackgroundTransparency = 1
	tText.Font = Enum.Font.BuilderSansBold
	tText.TextScaled = true
	tText.TextColor3 = Color3.fromRGB(220, 240, 255)
	tText.Text = "Мир №1: INSIDE THE FRIDGE\nКоманда до 4 исследователей"
	tText.Parent = tRows
	local holo = Build.Part(terminal, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 6, 6), CFrame = tBase * CFrame.new(0, 10, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Neon, Material = Enum.Material.Neon, Transparency = 0.5, CanCollide = false })
	Build.Float(holo, 0.5, 0.6)
	result.Prompts.Terminal = prompt(console, "Открыть", "Терминал экспедиций", { OpenUI = "Expedition" }, 0, 12)
	Build.Label(console, "🧊 ЭКСПЕДИЦИИ", C.Neon, 11, 10)
	result.Terminal = console

	-- NPC: Доктор Нора (вступление и подсказки)
	local nora, noraRoot = makeNpc(lobby, "Доктор Нора", "Глава исследований", CFrame.new(o + Vector3.new(-12, 3, 54)) * CFrame.Angles(0, math.rad(200), 0), Color3.fromRGB(234, 192, 160), Color3.fromRGB(240, 245, 255), Color3.fromRGB(60, 70, 110))
	result.Npcs.Nora = nora
	result.Prompts.Nora = prompt(noraRoot, "Поговорить", "Доктор Нора", { Action = "Talk", Npc = "Nora" }, 0, 10)

	-- Магазин (восток)
	local shop = Build.Model(lobby, "Shop")
	local sBase = CFrame.new(o + Vector3.new(68, 0, 10)) * CFrame.Angles(0, math.rad(-90), 0)
	local counter = Build.Part(shop, { Size = Vector3.new(18, 4, 4), CFrame = sBase * CFrame.new(0, 2, 0), Color = C.Wood, Material = Enum.Material.WoodPlanks })
	Build.Part(shop, { Size = Vector3.new(18.4, 0.4, 4.4), CFrame = sBase * CFrame.new(0, 4.2, 0), Color = C.Brass, Material = Enum.Material.Metal })
	for i = -1, 1 do
		local shelf = Build.Part(shop, { Size = Vector3.new(5, 12, 2), CFrame = sBase * CFrame.new(i * 6.5, 6, 6), Color = C.Wood, Material = Enum.Material.Wood })
		for j = 1, 3 do
			local item = Build.Ball(shop, (shelf.CFrame * CFrame.new(0, -5 + j * 3.2, -1.2)).Position, 1.4, ({ C.Neon, C.Pink, Color3.fromRGB(255, 220, 90) })[j], Enum.Material.Neon, { CanCollide = false })
			Build.Float(item, 0.2, 1)
		end
	end
	Build.Label(counter, "🛍️ МАГАЗИН", Color3.fromRGB(255, 210, 120), 8, 9)
	makeNpc(shop, "Люми", "Хранительница склада", sBase * CFrame.new(0, 3, 3) * CFrame.Angles(0, math.rad(180), 0), Color3.fromRGB(190, 140, 110), Color3.fromRGB(255, 160, 200), Color3.fromRGB(70, 60, 100))
	result.Prompts.Shop = prompt(counter, "Открыть", "Магазин", { OpenUI = "Shop" }, 0, 12)
	local sell = Build.Part(shop, { Size = Vector3.new(4, 3, 4), CFrame = sBase * CFrame.new(-12, 1.5, -1), Color = C.Dark, Material = Enum.Material.DiamondPlate })
	Build.Label(sell, "📦 Сдать находки", C.Ice, 4, 7)
	result.Prompts.Sell = prompt(sell, "Сдать", "Ресурсы за монеты", { Action = "SellAll" }, 0.5, 10)

	-- Мастерская улучшений (запад)
	local lab = Build.Model(lobby, "UpgradeLab")
	local lBase = CFrame.new(o + Vector3.new(-68, 0, 10)) * CFrame.Angles(0, math.rad(90), 0)
	local bench = Build.Part(lab, { Size = Vector3.new(16, 4, 5), CFrame = lBase * CFrame.new(0, 2, 0), Color = Color3.fromRGB(80, 90, 110), Material = Enum.Material.DiamondPlate })
	for i, toolColor in { C.Neon, Color3.fromRGB(255, 220, 120), Color3.fromRGB(190, 140, 255), Color3.fromRGB(140, 255, 190) } do
		local holoTool = Build.Part(lab, { Size = Vector3.new(1.6, 1.6, 1.6), CFrame = lBase * CFrame.new(-6 + (i - 1) * 4, 6, 0), Color = toolColor, Material = Enum.Material.Neon, Transparency = 0.2, CanCollide = false })
		Build.Float(holoTool, 0.4, 1.2)
		Build.Light(holoTool, toolColor, 8, 1)
	end
	Build.Label(bench, "🔧 МАСТЕРСКАЯ", C.Neon, 8, 9)
	makeNpc(lab, "Механик Болт", "Инженер инструментов", lBase * CFrame.new(0, 3, 4) * CFrame.Angles(0, math.rad(180), 0), Color3.fromRGB(140, 100, 80), Color3.fromRGB(90, 120, 170), Color3.fromRGB(50, 50, 60))
	result.Prompts.Upgrades = prompt(bench, "Открыть", "Улучшения инструментов", { OpenUI = "Upgrades" }, 0, 12)

	-- Галерея существ (северо-запад): пьедесталы с силуэтами
	local gallery = Build.Model(lobby, "CreatureGallery")
	local gBase = CFrame.new(o + Vector3.new(-62, 0, -58)) * CFrame.Angles(0, math.rad(45), 0)
	local gWall = Build.Part(gallery, { Size = Vector3.new(36, 16, 2), CFrame = gBase * CFrame.new(0, 8, -6), Color = Color3.fromRGB(30, 36, 64), Material = Enum.Material.Slate })
	Build.Label(gWall, "🐾 ГАЛЕРЕЯ СУЩЕСТВ", C.Pink, 10, 12)
	for i, petId in Pets.Order do
		local x = -15 + (i - 1) * 5
		local ped = Build.Pillar(gallery, (gBase * CFrame.new(x, 0, 0)).Position, 3, 3.6, C.Brass, Enum.Material.Metal)
		local def = Pets.Get(petId)
		local creature = CreatureModel.Build(petId, def, Pets.ResolveForm(petId, "Base"), 0.9)
		creature:PivotTo(gBase * CFrame.new(x, 5, 0) * CFrame.Angles(0, math.rad(180), 0))
		creature:SetAttribute("GalleryPet", petId)
		CollectionService:AddTag(creature, "GalleryCreature")
		creature.Parent = gallery
		Build.Float(creature, 0.3, 0.4)
		ped:SetAttribute("GalleryPet", petId)
	end
	result.Prompts.Gallery = prompt(gWall, "Открыть", "Коллекция существ", { OpenUI = "Collection" }, 0, 16)

	-- Таблицы лидеров (северо-восток)
	local boards = Build.Model(lobby, "Leaderboards")
	local bBase = CFrame.new(o + Vector3.new(62, 0, -58)) * CFrame.Angles(0, math.rad(-45), 0)
	for i, info in { { "Level", "⭐ ЛУЧШИЕ ПО УРОВНЮ" }, { "Creatures", "🐾 БОЛЬШЕ ВСЕХ СУЩЕСТВ" } } do
		local board = Build.Part(boards, { Size = Vector3.new(14, 18, 1), CFrame = bBase * CFrame.new((i - 1.5) * 15, 11, 0), Color = C.Dark, Material = Enum.Material.Glass })
		Build.Part(boards, { Size = Vector3.new(14.8, 18.8, 0.8), CFrame = board.CFrame * CFrame.new(0, 0, -0.3), Color = C.Brass, Material = Enum.Material.Metal })
		Build.Screen(board, Enum.NormalId.Front, info[2])
		board:SetAttribute("Board", info[1])
		CollectionService:AddTag(board, "LeaderboardBoard")
	end

	-- Доска заданий
	local qBoard = Build.Part(lobby, { Name = "QuestBoard", Size = Vector3.new(10, 7, 0.6), CFrame = CFrame.new(o + Vector3.new(34, 6, 44)) * CFrame.Angles(0, math.rad(-150), 0), Color = Color3.fromRGB(170, 120, 80), Material = Enum.Material.Wood })
	for i = 1, 5 do
		Build.Part(lobby, { Size = Vector3.new(1.8, 2.2, 0.1), CFrame = qBoard.CFrame * CFrame.new(-3.6 + i * 1.3, (i % 2) * 1.2 - 0.5, -0.35) * CFrame.Angles(0, 0, math.rad((i - 3) * 4)), Color = Color3.fromRGB(250, 240, 215), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	end
	Build.Part(lobby, { Size = Vector3.new(0.6, 6, 0.6), CFrame = CFrame.new(o + Vector3.new(34, 3, 44)), Color = C.Wood, Material = Enum.Material.Wood })
	Build.Label(qBoard, "📜 ЗАДАНИЯ", Color3.fromRGB(255, 230, 160), 5.5, 8)
	result.Prompts.Quests = prompt(qBoard, "Открыть", "Доска заданий", { OpenUI = "Quests" }, 0, 12)

	-- Ежедневные награды: машина подарков
	local daily = Build.Model(lobby, "DailyMachine")
	local dPos = o + Vector3.new(-34, 0, 44)
	local machine = Build.Part(daily, { Size = Vector3.new(6, 8, 5), CFrame = CFrame.new(dPos + Vector3.new(0, 4, 0)), Color = C.Pink, Material = Enum.Material.SmoothPlastic })
	local globe = Build.Ball(daily, dPos + Vector3.new(0, 10.5, 0), 6, Color3.fromRGB(200, 240, 255), Enum.Material.Glass, { Transparency = 0.5 })
	for i = 1, 6 do
		local gift = Build.Part(daily, { Size = Vector3.one * 1.1, CFrame = CFrame.new(dPos + Vector3.new(math.cos(i) * 1.5, 10 + (i % 3) * 0.6, math.sin(i) * 1.5)), Color = ({ C.Neon, Color3.fromRGB(255, 220, 90), Color3.fromRGB(140, 255, 190) })[i % 3 + 1], Material = Enum.Material.Neon, CanCollide = false })
		Build.Float(gift, 0.3, 2)
	end
	Build.Light(globe, C.Pink, 14, 1.2)
	Build.Label(machine, "🎁 НАГРАДА ДНЯ", Color3.fromRGB(255, 200, 230), 11, 9)
	result.Prompts.Daily = prompt(machine, "Получить", "Ежедневная награда", { Action = "ClaimDaily" }, 0.6, 10)

	-- Сцена питомцев (за холодильником)
	local stage = Build.Model(lobby, "PetStage")
	local stPos = o + Vector3.new(0, 0, -62)
	local stageFloor = Build.Pillar(stage, stPos, 2, 26, Color3.fromRGB(70, 50, 110), Enum.Material.Marble)
	local stageRing = Build.Pillar(stage, stPos + Vector3.new(0, 2, 0), 0.2, 27, C.Pink, Enum.Material.Neon, { CanCollide = false })
	Build.Pulse(stageRing, 1.2)
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2
		local lampPos = stPos + Vector3.new(math.cos(a) * 15, 12, math.sin(a) * 15)
		local lamp = Build.Part(stage, { Size = Vector3.new(1.5, 1.5, 2.5), CFrame = CFrame.lookAt(lampPos, stPos + Vector3.new(0, 2, 0)), Color = C.Dark, Material = Enum.Material.Metal })
		Build.Spot(lamp, ({ C.Pink, C.Neon, Color3.fromRGB(255, 220, 120), Color3.fromRGB(150, 255, 190) })[i], 30, 3, 40, Enum.NormalId.Front)
		Build.Part(stage, { Size = Vector3.new(0.4, 12, 0.4), CFrame = CFrame.new(lampPos - Vector3.new(0, 6, 0)), Color = C.Dark, Material = Enum.Material.Metal })
	end
	Build.Label(stageFloor, "✨ СЦЕНА ПИТОМЦЕВ", C.Pink, 7, 10)
	result.Prompts.Stage = prompt(stageFloor, "Показать питомца", "Сцена", { Action = "ShowPet" }, 0, 16)
	result.StageCenter = stPos

	-- Информационные панели у спавна
	infoPanel(lobby, CFrame.new(o + Vector3.new(14, 0, 62)) * CFrame.Angles(0, math.rad(200), 0), "КАК ИГРАТЬ", {
		"1. Подойди к терминалу у холодильника",
		"2. Собери команду или иди один",
		"3. Исследуй ледяной мир и решай загадки",
		"4. Найди Крими и других существ!",
	})
	infoPanel(lobby, CFrame.new(o + Vector3.new(-28, 0, 20)) * CFrame.Angles(0, math.rad(120), 0), "НОВОСТИ БЮРО", {
		"Открыт мир: INSIDE THE FRIDGE",
		"Скоро: Старый телевизор…",
		"Говорят, в холодильнике живёт дракон",
	})

	-- Будущие миры: таинственные предметы под стеклом (намёк на обновления)
	local futures = { { "Старый телевизор", Color3.fromRGB(120, 255, 160) }, { "Чемодан", Color3.fromRGB(255, 180, 90) }, { "Аквариум", Color3.fromRGB(90, 200, 255) }, { "Старая книга", Color3.fromRGB(230, 150, 255) } }
	for i, f in futures do
		local fx = -96 + (i - 1) * 64
		local fPos = o + Vector3.new(fx, 0, -105)
		local caseBase = Build.Part(lobby, { Size = Vector3.new(8, 3, 8), CFrame = CFrame.new(fPos + Vector3.new(0, 1.5, 0)), Color = C.Dark, Material = Enum.Material.Marble })
		Build.Part(lobby, { Size = Vector3.new(7, 7, 7), CFrame = CFrame.new(fPos + Vector3.new(0, 6.5, 0)), Color = Color3.fromRGB(200, 230, 255), Material = Enum.Material.Glass, Transparency = 0.7 })
		local orb = Build.Ball(lobby, fPos + Vector3.new(0, 6.5, 0), 2.5, f[2], Enum.Material.Neon, { CanCollide = false })
		Build.Float(orb, 0.5, 0.5)
		Build.Light(orb, f[2], 10, 1)
		Build.Label(caseBase, "🔒 " .. f[1] .. "\nСкоро", f[2], 9, 7)
	end

	-- Секреты лобби (каждый даёт награду один раз)
	local duck = Build.Ball(lobby, o + Vector3.new(68, 13.4, 16), 1.2, Color3.fromRGB(255, 220, 60), Enum.Material.SmoothPlastic)
	Build.Ball(lobby, o + Vector3.new(68, 14.2, 15.6), 0.8, Color3.fromRGB(255, 220, 60), Enum.Material.SmoothPlastic)
	result.Prompts.SecretDuck = prompt(duck, "Пискнуть", "Резиновая утка?", { Action = "Secret", Secret = "LobbyDuck" }, 0, 6)
	local vent = Build.Part(lobby, { Size = Vector3.new(4, 3, 0.4), CFrame = CFrame.new(o + Vector3.new(-127.8, 1.5, 100)) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(150, 155, 165), Material = Enum.Material.DiamondPlate })
	result.Prompts.SecretVent = prompt(vent, "Заглянуть", "Вентиляция", { Action = "Secret", Secret = "LobbyVent" }, 1, 6)
	local catHolo = Build.Part(lobby, { Size = Vector3.new(1.5, 1.2, 2.2), CFrame = CFrame.new(o + Vector3.new(110, 46.8, -95)), Color = C.Neon, Material = Enum.Material.ForceField, CanCollide = false })
	Build.Float(catHolo, 0.2, 0.8)
	result.Prompts.SecretCat = prompt(catHolo, "Погладить", "Кот-голограмма", { Action = "Secret", Secret = "LobbyCat" }, 0, 12)
	-- Лестница-балка к коту на крыше (паркур-секрет)
	for i = 1, 9 do
		Build.Part(lobby, { Size = Vector3.new(4, 1, 4), CFrame = CFrame.new(o + Vector3.new(124, 4 + i * 4.6, -40 - i * 6)), Color = C.Brass, Material = Enum.Material.Metal })
	end

	-- Жилой отсек: личные базы
	local plotsFolder = Build.Folder(lobby, "Plots")
	local count = GameConfig.Lobby.BasePlotCount
	for i = 1, count do
		local x = -105 + (i - 1) * 30
		local plotCf = CFrame.new(o + Vector3.new(x, 0, 112))
		local plot = Build.Model(plotsFolder, "Plot" .. i)
		Build.Part(plot, { Name = "Floor", Size = Vector3.new(26, 0.6, 22), CFrame = plotCf * CFrame.new(0, 0.3, 0), Color = Color3.fromRGB(70, 80, 120), Material = Enum.Material.WoodPlanks })
		Build.Part(plot, { Size = Vector3.new(26, 12, 1), CFrame = plotCf * CFrame.new(0, 6, 11), Color = C.Wall:Lerp(Color3.new(1, 1, 1), 0.06), Material = Enum.Material.Plaster })
		if i < count then
			Build.Part(plot, { Size = Vector3.new(1, 8, 22), CFrame = plotCf * CFrame.new(14.5, 4, 0), Color = C.Brass, Material = Enum.Material.Metal, Transparency = 0.2 })
		end
		local sign = Build.Part(plot, { Name = "Sign", Size = Vector3.new(10, 2.5, 0.4), CFrame = plotCf * CFrame.new(0, 10, 10.3) * CFrame.Angles(0, math.rad(180), 0), Color = C.Dark, Material = Enum.Material.Metal })
		local signGui = Instance.new("SurfaceGui")
		signGui.Face = Enum.NormalId.Front
		signGui.LightInfluence = 0
		local signText = Instance.new("TextLabel")
		signText.Name = "Owner"
		signText.Size = UDim2.fromScale(1, 1)
		signText.BackgroundTransparency = 1
		signText.Font = Enum.Font.BuilderSansExtraBold
		signText.TextScaled = true
		signText.TextColor3 = C.Neon
		signText.Text = "Свободная база"
		signText.Parent = signGui
		signGui.Parent = sign
		local terminalPart = Build.Part(plot, { Name = "BaseTerminal", Size = Vector3.new(2.5, 3.5, 1.5), CFrame = plotCf * CFrame.new(-10, 1.75, -8), Color = C.Dark, Material = Enum.Material.Metal })
		local terminalScreen = Build.Part(plot, { Size = Vector3.new(2, 1.4, 0.2), CFrame = terminalPart.CFrame * CFrame.new(0, 1, -0.8), Color = C.Neon, Material = Enum.Material.Neon, CanCollide = false })
		Build.Pulse(terminalScreen, 1)
		prompt(terminalPart, "Настроить", "Моя база", { OpenUI = "Base", Plot = i }, 0, 8)
		plot:SetAttribute("PlotIndex", i)
		table.insert(result.Plots, { Model = plot, CFrame = plotCf, Sign = signText, Index = i })
	end

	-- Снежинки, падающие из стеклянного купола (уютная атмосфера)
	local snowEmitter = Build.Part(lobby, { Size = Vector3.new(200, 1, 200), CFrame = CFrame.new(o + Vector3.new(0, 44, 10)), Transparency = 1, CanCollide = false, CanQuery = false })
	Build.Particles(snowEmitter, "Snow", Color3.fromRGB(230, 245, 255), 25)

	return result
end

return LobbyBuilder
