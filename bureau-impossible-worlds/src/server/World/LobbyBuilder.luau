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
	  Action = "ClaimDaily" | "SellAll" | "ShowPet" | "Talk" | "Secret" | "StarRush" | "Memory"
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
	Fridge = Color3.fromRGB(170, 222, 212), -- мятный ретро-холодильник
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
-- Номер готовой модели персонажа в Assets.Props/Npc для каждого NPC
local makeChibi

-- Мультяшные округлые персонажи: большая голова, глаза-бусинки, румянец.
-- Всё из сфер/эллипсоидов (SpecialMesh Sphere), никаких кубов.
local NPC_STYLE = {
	["Доктор Нора"] = { Skin = Color3.fromRGB(245, 205, 175), Hair = Color3.fromRGB(150, 90, 200), Outfit = Color3.fromRGB(250, 252, 255), Under = Color3.fromRGB(90, 110, 220), Accent = Color3.fromRGB(120, 230, 255), Kind = "Scientist" },
	["Люми"] = { Skin = Color3.fromRGB(255, 220, 195), Hair = Color3.fromRGB(255, 140, 190), Outfit = Color3.fromRGB(255, 170, 210), Under = Color3.fromRGB(255, 240, 250), Accent = Color3.fromRGB(255, 230, 120), Kind = "Keeper" },
	["Механик Болт"] = { Skin = Color3.fromRGB(200, 150, 115), Hair = Color3.fromRGB(90, 60, 40), Outfit = Color3.fromRGB(80, 140, 230), Under = Color3.fromRGB(255, 200, 80), Accent = Color3.fromRGB(255, 190, 60), Kind = "Mechanic" },
}

local function blob(parent, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?, name: string?)
	local part = Build.Part(parent, { Name = name or "Blob", Size = size, CFrame = cf, Color = color, Material = material or Enum.Material.SmoothPlastic, CanCollide = false })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

makeChibi = function(parent, name: string, cf: CFrame)
	local st = NPC_STYLE[name] or NPC_STYLE["Доктор Нора"]
	local model = Build.Model(parent, name)
	local g = cf * CFrame.new(0, -3, 0) -- точка на земле
	local dark = Color3.fromRGB(40, 35, 55)
	-- ножки и ботинки
	for _, x in { -0.55, 0.55 } do
		blob(model, g * CFrame.new(x, 0.9, 0), Vector3.new(0.7, 1.4, 0.7), st.Under)
		blob(model, g * CFrame.new(x, 0.3, -0.15), Vector3.new(0.9, 0.6, 1.2), dark)
	end
	-- тело-капелька
	local body = blob(model, g * CFrame.new(0, 2.4, 0), Vector3.new(2.4, 2.6, 2), st.Outfit, Enum.Material.SmoothPlastic, "Body")
	model.PrimaryPart = body
	if st.Kind == "Scientist" then
		-- халат расходится, под ним цветная кофта и бейдж
		blob(model, g * CFrame.new(0, 2.6, -0.75), Vector3.new(0.9, 1.6, 0.6), st.Under)
		local badge = blob(model, g * CFrame.new(0.6, 2.9, -0.95), Vector3.new(0.4, 0.4, 0.15), st.Accent, Enum.Material.Neon)
		Build.Pulse(badge, 2)
	elseif st.Kind == "Keeper" then
		-- пышная юбка и фартук
		blob(model, g * CFrame.new(0, 1.7, 0), Vector3.new(3, 1.3, 2.6), st.Outfit)
		blob(model, g * CFrame.new(0, 2.1, -0.9), Vector3.new(1.4, 1.6, 0.5), st.Under)
	else
		-- комбинезон с карманом и пояс с инструментами
		blob(model, g * CFrame.new(0, 2.7, -0.85), Vector3.new(1, 0.8, 0.4), st.Accent)
		blob(model, g * CFrame.new(0, 1.8, 0), Vector3.new(2.5, 0.45, 2.1), Color3.fromRGB(120, 80, 50))
		Build.Part(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.35, 0.35), CFrame = g * CFrame.new(1.15, 1.6, -0.3) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(190, 195, 205), Material = Enum.Material.Metal, CanCollide = false })
	end
	-- ручки
	for _, side in { -1, 1 } do
		blob(model, g * CFrame.new(side * 1.25, 2.4, 0) * CFrame.Angles(0, 0, math.rad(side * 18)), Vector3.new(0.6, 1.5, 0.6), st.Outfit)
		blob(model, g * CFrame.new(side * 1.45, 1.6, -0.05), Vector3.new(0.6, 0.6, 0.6), st.Skin)
	end
	-- голова
	local hy = 4.9
	blob(model, g * CFrame.new(0, hy, 0), Vector3.new(2.9, 2.7, 2.7), st.Skin, Enum.Material.SmoothPlastic, "Head")
	-- глаза-бусинки с бликами
	for _, x in { -0.55, 0.55 } do
		blob(model, g * CFrame.new(x, hy + 0.05, -1.25), Vector3.new(0.45, 0.65, 0.3), dark, Enum.Material.SmoothPlastic)
		blob(model, g * CFrame.new(x + 0.08, hy + 0.2, -1.38), Vector3.new(0.16, 0.16, 0.1), Color3.new(1, 1, 1), Enum.Material.Neon)
		blob(model, g * CFrame.new(x * 1.6, hy - 0.4, -1.12), Vector3.new(0.5, 0.28, 0.2), Color3.fromRGB(255, 150, 160))
	end
	-- улыбка
	blob(model, g * CFrame.new(0, hy - 0.55, -1.27), Vector3.new(0.5, 0.18, 0.15), Color3.fromRGB(150, 60, 70))
	-- причёски и головные уборы
	if st.Kind == "Scientist" then
		blob(model, g * CFrame.new(0, hy + 0.7, 0.2), Vector3.new(3.1, 1.8, 2.9), st.Hair)
		blob(model, g * CFrame.new(0, hy + 1.7, 0.6), Vector3.new(1.3, 1.3, 1.3), st.Hair) -- пучок
		for _, x in { -1.2, 1.2 } do
			blob(model, g * CFrame.new(x, hy - 0.3, 0.2), Vector3.new(0.7, 1.8, 1.6), st.Hair)
		end
		-- очки-кругляши
		for _, x in { -0.55, 0.55 } do
			Build.Part(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 0.85, 0.85), CFrame = g * CFrame.new(x, hy + 0.05, -1.42) * CFrame.Angles(0, math.rad(90), 0), Color = st.Accent, Material = Enum.Material.Glass, Transparency = 0.5, CanCollide = false })
		end
	elseif st.Kind == "Keeper" then
		blob(model, g * CFrame.new(0, hy + 0.6, 0.25), Vector3.new(3.1, 1.9, 2.9), st.Hair)
		for _, x in { -1.6, 1.6 } do -- хвостики
			blob(model, g * CFrame.new(x, hy + 0.3, 0.4), Vector3.new(1, 1.3, 1), st.Hair)
		end
		-- бантик
		for _, x in { -0.45, 0.45 } do
			blob(model, g * CFrame.new(x, hy + 1.55, -0.1) * CFrame.Angles(0, 0, math.rad(x > 0 and -25 or 25)), Vector3.new(0.8, 0.5, 0.35), st.Accent, Enum.Material.Neon)
		end
	else
		-- каска и защитные очки на лбу
		blob(model, g * CFrame.new(0, hy + 0.75, 0), Vector3.new(3.1, 1.9, 3), st.Accent)
		Build.Part(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.18, 3.6, 3.6), CFrame = g * CFrame.new(0, hy + 0.35, -0.15) * CFrame.Angles(0, 0, math.rad(90)), Color = st.Accent, Material = Enum.Material.SmoothPlastic, CanCollide = false })
		for _, x in { -0.55, 0.55 } do
			Build.Part(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 0.7, 0.7), CFrame = g * CFrame.new(x, hy + 0.65, -1.3) * CFrame.Angles(0, math.rad(90), math.rad(-15)), Color = Color3.fromRGB(120, 220, 255), Material = Enum.Material.Neon, Transparency = 0.2, CanCollide = false })
		end
		blob(model, g * CFrame.new(0, hy - 0.85, -1.05), Vector3.new(1.4, 0.5, 0.6), st.Hair) -- усы
	end
	-- невидимая «опора» для подсказок и надписи
	local root = Build.Part(model, { Name = "HumanoidRootPart", Size = Vector3.new(2.6, 6, 2.6), CFrame = g * CFrame.new(0, 3, 0), Transparency = 1, CanCollide = true })
	Build.Float(model, 0.12, 0)
	return model, root
end

local NPC_MODEL = { ["Доктор Нора"] = 1, ["Люми"] = 2, ["Механик Болт"] = 3 }

local function makeNpc(parent, name: string, title: string, cf: CFrame, skin: Color3, shirt: Color3, pants: Color3)
	-- Сначала красивая готовая модель персонажа (если загружена в Assets.Props/Npc)
	local _, yaw, _ = cf:ToEulerAnglesYXZ()
	local propNpc = Build.Prop(parent, "Npc", cf.Position - Vector3.new(0, 3, 0), 5.6, NPC_MODEL[name] or 1, yaw)
	if propNpc then
		propNpc.Name = name
		for _, d in propNpc:GetDescendants() do
			if d:IsA("Humanoid") then
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
		end
		local head = propNpc:FindFirstChild("Head", true)
		local proot = propNpc:FindFirstChild("HumanoidRootPart", true) or propNpc.PrimaryPart or propNpc:FindFirstChildWhichIsA("BasePart", true)
		Build.Label(head or proot, name .. "\n<font size=\"14\">" .. title .. "</font>", Color3.fromRGB(255, 240, 200), head and 2.2 or 4.2, 7).TextLabel.RichText = true
		propNpc:SetAttribute("NpcName", name)
		CollectionService:AddTag(propNpc, "Npc")
		return propNpc, proot
	end
	local model, root = makeChibi(parent, name, cf)
	Build.Label(root, name .. "\n<font size=\"14\">" .. title .. "</font>", Color3.fromRGB(255, 240, 200), 6.4, 7).TextLabel.RichText = true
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
	local doorParts = { door }
	for _, info in { { freezer, 2.5 }, { door, 5 } } do
		local d, len = info[1], info[2]
		local handle = Build.Part(fridge, { Size = Vector3.new(0.7, len, 0.7), CFrame = d.CFrame * CFrame.new(W / 2 - 2, 0, 0.9), Color = C.Chrome, Material = Enum.Material.Metal, Reflectance = 0.4 })
		if d == door then
			table.insert(doorParts, handle)
		end
		for _, y in { -len / 2 + 0.3, len / 2 - 0.3 } do
			local bracket = Build.Part(fridge, { Size = Vector3.new(0.5, 0.5, 0.8), CFrame = handle.CFrame * CFrame.new(0, y, -0.55), Color = C.Chrome, Material = Enum.Material.Metal })
			if d == door then
				table.insert(doorParts, bracket)
			end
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
		local magnet = Build.Part(fridge, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 1.4, 1.4), CFrame = door.CFrame * CFrame.new(m[1], m[2], 0.5) * CFrame.Angles(0, math.rad(90), 0), Color = m[3], Material = Enum.Material.SmoothPlastic })
		table.insert(doorParts, magnet)
	end
	-- Дверь приоткрыта: изнутри льётся голубой свет и вылетают снежинки
	local hinge = door.CFrame * CFrame.new(-(W - 0.6) / 2, 0, -0.4)
	local swing = hinge * CFrame.Angles(0, math.rad(-38), 0) * hinge:Inverse()
	for _, part in doorParts do
		part.CFrame = swing * part.CFrame
	end
	doorSeam:Destroy()
	-- Внутри — тёмная глубина и переливающийся вихрь-портал (ForceField сам анимируется)
	local doorway = front * CFrame.new(0, 2.1 + (H - 14) / 2 + 0.5, 0)
	Build.Part(fridge, { Name = "Inside", Size = Vector3.new(W - 1.4, H - 15, 0.3), CFrame = doorway * CFrame.new(0, 0, -0.1), Color = Color3.fromRGB(18, 24, 70), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	for i, k in { 1, 0.72, 0.46, 0.22 } do
		Build.Part(fridge, {
			Name = "Vortex",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.1, (H - 16) * k, (W - 2) * k),
			CFrame = doorway * CFrame.new(0, 0, 0.05 + i * 0.06) * CFrame.Angles(0, math.rad(90), 0),
			Color = i % 2 == 1 and Color3.fromRGB(70, 200, 255) or Color3.fromRGB(190, 120, 255),
			Material = Enum.Material.ForceField,
			CanCollide = false,
			CastShadow = false,
		})
	end
	local core = Build.Part(fridge, { Name = "PortalCore", Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 2.4, 2.4), CFrame = doorway * CFrame.new(0, 0, 0.4), Color = Color3.fromRGB(150, 235, 255), Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.2 })
	Build.Pulse(core, 1.2)
	Build.Light(core, Color3.fromRGB(120, 210, 255), 30, 1.2, true)
	local spill = Build.Spot(core, Color3.fromRGB(160, 230, 255), 40, 1.4, 70, Enum.NormalId.Front)
	spill.Shadows = true
	local blizzard = Build.Particles(core, "Snow", Color3.fromRGB(235, 250, 255), 45)
	blizzard.EmissionDirection = Enum.NormalId.Front
	blizzard.Speed = NumberRange.new(6, 12)
	blizzard.SpreadAngle = Vector2.new(35, 25)
	blizzard.Acceleration = Vector3.new(0, -2, 0)
	blizzard.Size = NumberSequence.new(0.45)
	Build.Particles(core, "Sparkle", Color3.fromRGB(170, 240, 255), 25)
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
-- Площадь Бюро на летающем острове
---------------------------------------------------------------------------
local PLAZA_CENTER = Vector3.new(0, 0, 10)
local ISLAND_RADIUS = 150

local function rng(seed: number)
	return Random.new(seed)
end

-- Остров из рельефа: трава сверху, каменный "корень" снизу
local function terrainIsland(top: Vector3, radius: number, depthSteps: number)
	local terrain = workspace.Terrain
	terrain:FillCylinder(CFrame.new(top - Vector3.new(0, 3.3, 0)), 6, radius, Enum.Material.Grass)
	for i = 1, depthSteps do
		local r = radius * (1 - i / (depthSteps + 1.2))
		terrain:FillCylinder(CFrame.new(top - Vector3.new(0, 6 + i * radius * 0.09, 0)), radius * 0.1, r, i % 2 == 0 and Enum.Material.Slate or Enum.Material.Rock)
	end
	terrain:FillBall(top - Vector3.new(0, 6 + depthSteps * radius * 0.1, 0), math.max(radius * 0.12, 3), Enum.Material.Rock)
end

local function tree(parent, pos: Vector3, style: string, r)
	-- Готовая 3D-модель, если она есть в плейсе (светящееся дерево вместо кристального)
	local prop = Build.Prop(parent, style == "Crystal" and "GlowTree" or "LobbyTree", pos, 16 + r:NextNumber() * 8, r:NextInteger(1, 12), r:NextNumber() * math.pi * 2)
	if prop then
		if r:NextNumber() < 0.5 then
			Build.Prop(parent, "Bush", pos + Vector3.new(r:NextNumber(-7, 7), 0, r:NextNumber(-7, 7)), 3 + r:NextNumber() * 2, 1, r:NextNumber() * 6)
		end
		return prop
	end
	local h = 9 + r:NextNumber() * 7
	local model = Build.Model(parent, "Tree")
	Build.Pillar(model, pos, h, 1.6 + r:NextNumber() * 0.8, Color3.fromRGB(110, 72, 52), Enum.Material.Wood)
	local leaf, material = Color3.fromRGB(90, 200, 110), Enum.Material.Grass
	if style == "Blossom" then
		leaf = Color3.fromRGB(255, 150, 205)
	elseif style == "Violet" then
		leaf = Color3.fromRGB(170, 120, 255)
	elseif style == "Crystal" then
		leaf, material = Color3.fromRGB(120, 235, 255), Enum.Material.Neon
	end
	if style == "Crystal" then
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2
			Build.Part(model, { Size = Vector3.new(1.4, 6 + r:NextNumber() * 4, 1.4), CFrame = CFrame.new(pos + Vector3.new(0, h, 0)) * CFrame.Angles(0, a, math.rad(35)) * CFrame.new(0, 3, 0), Color = leaf, Material = material, Transparency = 0.15, CanCollide = false })
		end
		Build.Light(model:FindFirstChildWhichIsA("BasePart"), leaf, 16, 1.2)
	else
		for i = 1, 4 do
			local off = Vector3.new(r:NextNumber(-2.5, 2.5), r:NextNumber(-1, 2), r:NextNumber(-2.5, 2.5))
			Build.Ball(model, pos + Vector3.new(0, h, 0) + off, 6 + r:NextNumber() * 3, leaf:Lerp(Color3.new(1, 1, 1), r:NextNumber() * 0.15), material, { CanCollide = false })
		end
	end
	return model
end

local function mushroom(parent, pos: Vector3, color: Color3, scale: number)
	local pick = math.floor(color.R * 7 + color.G * 5 + color.B * 3 + scale * 10)
	local prop = Build.Prop(parent, "Mushroom", pos, 4.5 * scale, pick, pick * 0.7)
	if prop then
		local part = prop:FindFirstChildWhichIsA("BasePart", true)
		if part then
			Build.Light(part, color, 10 * scale, 0.8)
		end
		return
	end
	Build.Pillar(parent, pos, 2.2 * scale, 0.8 * scale, Color3.fromRGB(245, 240, 230), Enum.Material.SmoothPlastic, { CanCollide = false })
	local cap = Build.Ball(parent, pos + Vector3.new(0, 2.2 * scale, 0), 2.6 * scale, color, Enum.Material.Neon, { CanCollide = false })
	Build.Light(cap, color, 8 * scale, 0.8)
	Build.Pulse(cap, 0.6)
end

local function crystalCluster(parent, pos: Vector3, color: Color3, scale: number, r)
	local prop = Build.Prop(parent, "Crystal", pos, 6 * scale, r:NextInteger(1, 12), r:NextNumber() * math.pi * 2)
	if prop then
		local part = prop:FindFirstChildWhichIsA("BasePart", true)
		if part then
			Build.Light(part, color, 14 * scale, 1.2)
		end
		return part
	end
	local first
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2 + r:NextNumber()
		local h = (3 + r:NextNumber() * 4) * scale
		local part = Build.Part(parent, { Size = Vector3.new(1.3 * scale, h, 1.3 * scale), CFrame = CFrame.new(pos) * CFrame.Angles(0, a, math.rad(i == 1 and 0 or 25)) * CFrame.new(0, h / 2, 0), Color = color, Material = Enum.Material.Neon, Transparency = 0.1, CanCollide = false })
		first = first or part
	end
	Build.Light(first, color, 14 * scale, 1.5)
	return first
end

local function waterfall(parent, top: Vector3, height: number)
	local fall = Build.Part(parent, { Size = Vector3.new(5, height, 1), CFrame = CFrame.new(top - Vector3.new(0, height / 2, 0)), Color = Color3.fromRGB(130, 210, 255), Material = Enum.Material.Glass, Transparency = 0.35, CanCollide = false })
	Build.Pulse(fall, 2)
	local base = Build.Part(parent, { Size = Vector3.new(6, 1, 6), CFrame = CFrame.new(top - Vector3.new(0, height, 0)), Transparency = 1, CanCollide = false })
	Build.Particles(base, "Mist", Color3.fromRGB(210, 240, 255), 4)
	Build.Particles(fall, "Sparkle", Color3.fromRGB(200, 240, 255), 8)
end

-- Маленький летающий остров с деревьями, кристаллами и водопадом
local function floatingIsland(parent, top: Vector3, radius: number, seed: number)
	local r = rng(seed)
	local folder = Build.Folder(parent, "FloatingIsland")
	terrainIsland(top, radius, 4)
	local styles = { "Green", "Blossom", "Violet", "Crystal" }
	for i = 1, math.max(1, math.floor(radius / 9)) do
		local a = r:NextNumber() * math.pi * 2
		local d = r:NextNumber() * radius * 0.6
		tree(folder, top + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d), styles[r:NextInteger(1, #styles)], r)
	end
	local colors = { Color3.fromRGB(190, 120, 255), Color3.fromRGB(110, 230, 255), Color3.fromRGB(255, 200, 90) }
	for i = 1, 2 do
		local a = r:NextNumber() * math.pi * 2
		crystalCluster(folder, top + Vector3.new(math.cos(a) * radius * 0.5, 0, math.sin(a) * radius * 0.5), colors[r:NextInteger(1, #colors)], 1 + r:NextNumber(), r)
	end
	if seed % 2 == 0 then
		local a = r:NextNumber() * math.pi * 2
		waterfall(folder, top + Vector3.new(math.cos(a) * (radius - 1), -1, math.sin(a) * (radius - 1)), 40 + radius)
	end
	Build.Float(folder, 0, 0) -- метка для будущих анимаций; острова стоят на месте
	return folder
end

-- Мост из досок с неоновыми перилами
local function bridge(parent, from: Vector3, to: Vector3)
	local folder = Build.Folder(parent, "Bridge")
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local count = math.floor(flat.Magnitude / 2.2)
	for i = 0, count do
		local t = i / count
		local p = from:Lerp(to, t) - Vector3.new(0, math.sin(t * math.pi) * 3, 0)
		local cf = CFrame.lookAt(p, p + flat)
		Build.Part(folder, { Size = Vector3.new(7, 0.6, 2), CFrame = cf * CFrame.Angles(0, 0, math.rad((i % 3 - 1) * 1.5)), Color = Color3.fromRGB(150, 100, 65), Material = Enum.Material.WoodPlanks })
		if i % 3 == 0 then
			for _, x in { -3.4, 3.4 } do
				local post = Build.Part(folder, { Size = Vector3.new(0.5, 3, 0.5), CFrame = cf * CFrame.new(x, 1.5, 0), Color = Color3.fromRGB(110, 75, 50), Material = Enum.Material.Wood })
				local bulb = Build.Ball(folder, (cf * CFrame.new(x, 3.2, 0)).Position, 0.7, Color3.fromRGB(150, 230, 255), Enum.Material.Neon, { CanCollide = false })
				if i % 6 == 0 then
					Build.Light(bulb, Color3.fromRGB(150, 230, 255), 10, 1)
				end
				post.CanCollide = true
			end
		end
	end
	-- Невидимые бортики, чтобы не упасть с моста
	local mid = (from + to) / 2
	for _, x in { -3.6, 3.6 } do
		Build.Part(folder, { Size = Vector3.new(0.5, 6, flat.Magnitude), CFrame = CFrame.lookAt(mid, mid + flat) * CFrame.new(x, 1, 0), Transparency = 1 })
	end
	return folder
end

-- Арка-портал в будущий мир (пока закрыта)
local function portalArch(parent, pos: Vector3, title: string, color: Color3)
	local model = Build.Model(parent, "FuturePortal")
	local cf = CFrame.lookAt(pos, Vector3.new(PLAZA_CENTER.X, pos.Y, PLAZA_CENTER.Z))
	for _, x in { -6, 6 } do
		Build.Part(model, { Size = Vector3.new(3, 18, 3), CFrame = cf * CFrame.new(x, 9, 0), Color = Color3.fromRGB(120, 110, 150), Material = Enum.Material.Cobblestone })
		local gem = Build.Part(model, { Size = Vector3.new(1.4, 1.4, 1.4), CFrame = cf * CFrame.new(x, 12, -1.6) * CFrame.Angles(0, 0, math.rad(45)), Color = color, Material = Enum.Material.Neon })
		Build.Pulse(gem, 1)
	end
	Build.Part(model, { Size = Vector3.new(16, 3, 3.4), CFrame = cf * CFrame.new(0, 19, 0), Color = Color3.fromRGB(120, 110, 150), Material = Enum.Material.Cobblestone })
	Build.Wedge(model, { Size = Vector3.new(3.4, 3, 6), CFrame = cf * CFrame.new(-5, 22, 0) * CFrame.Angles(0, math.rad(90), 0), Color = color:Lerp(Color3.new(0, 0, 0), 0.3), Material = Enum.Material.Slate })
	Build.Wedge(model, { Size = Vector3.new(3.4, 3, 6), CFrame = cf * CFrame.new(5, 22, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = color:Lerp(Color3.new(0, 0, 0), 0.3), Material = Enum.Material.Slate })
	local swirl = Build.Part(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 13, 13), CFrame = cf * CFrame.new(0, 9.5, 0) * CFrame.Angles(0, math.rad(90), 0), Color = color, Material = Enum.Material.Neon, Transparency = 0.45, CanCollide = true })
	Build.Pulse(swirl, 0.8)
	Build.Light(swirl, color, 22, 2)
	Build.Particles(swirl, "Sparkle", color, 10)
	Build.Label(swirl, "🔒 " .. title .. "\n<font size=\"16\">Скоро открытие</font>", color:Lerp(Color3.new(1, 1, 1), 0.4), 12, 12).TextLabel.RichText = true
	return model
end

-- Главное здание Бюро с башней и вращающимся "аномальным компасом"
-- Вывеска "Бюро" на табличке (общая для готовой модели и запасного здания)
local function bureauSign(model, cf: CFrame)
	local sign = Build.Part(model, { Size = Vector3.new(44, 5, 0.6), CFrame = cf, Color = Color3.fromRGB(40, 40, 90), Material = Enum.Material.SmoothPlastic })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.BuilderSansExtraBold
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(140, 235, 255)
	text.TextStrokeTransparency = 0.3
	text.Text = "✦ БЮРО НЕВОЗМОЖНЫХ НАХОДОК ✦"
	text.Parent = gui
	gui.Parent = sign
	return sign
end

-- Аномальный компас: кольца, вращающиеся над зданием
local function anomalyCompass(model, at: Vector3)
	local compass = Build.Model(model, "AnomalyCompass")
	for i, size in { 26, 20, 14 } do
		local ring = Build.Part(compass, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, size, size), CFrame = CFrame.new(at) * CFrame.Angles(math.rad(i * 35), math.rad(i * 50), math.rad(90)), Color = ({ Color3.fromRGB(110, 230, 255), Color3.fromRGB(200, 130, 255), Color3.fromRGB(255, 210, 110) })[i], Material = Enum.Material.Neon, Transparency = 0.35, CanCollide = false })
		ring.CastShadow = false
	end
	local core = Build.Ball(compass, at, 4, Color3.fromRGB(255, 255, 255), Enum.Material.Neon, { CanCollide = false })
	Build.Light(core, Color3.fromRGB(200, 240, 255), 60, 3)
	Build.Particles(core, "Sparkle", Color3.fromRGB(200, 240, 255), 20)
	Build.Float(compass, 1.5, 0.35)
end

local function bureauBuilding(parent, pos: Vector3)
	local model = Build.Model(parent, "BureauBuilding")
	-- Готовая 3D-модель здания (если есть в Assets.Props/Building); фасад смотрит на площадь (+Z)
	local prop = Build.Prop(model, "Building", pos, 58, 1, math.pi)
	if prop then
		local _, size = prop:GetBoundingBox()
		local front = pos.Z + math.max(size.X, size.Z) / 2
		local signCf = CFrame.new(pos.X, pos.Y + 7, front + 6)
		bureauSign(model, signCf)
		for _, x in { -20, 20 } do
			Build.Pillar(model, Vector3.new(pos.X + x, pos.Y, front + 6), 9.5, 1, Color3.fromRGB(255, 205, 110), Enum.Material.Metal)
		end
		anomalyCompass(model, pos + Vector3.new(0, 76, 0))
		return model
	end
	local cf = CFrame.new(pos)
	local wall = Color3.fromRGB(236, 226, 250)
	local roof = Color3.fromRGB(95, 90, 200)
	local trim = Color3.fromRGB(255, 205, 110)
	Build.Part(model, { Size = Vector3.new(84, 26, 24), CFrame = cf * CFrame.new(0, 13, 0), Color = wall, Material = Enum.Material.SmoothPlastic })
	Build.Part(model, { Size = Vector3.new(86, 1.4, 26), CFrame = cf * CFrame.new(0, 26.7, 0), Color = trim, Material = Enum.Material.Metal })
	Build.Wedge(model, { Size = Vector3.new(86, 10, 13), CFrame = cf * CFrame.new(0, 32.4, 6.5), Color = roof, Material = Enum.Material.Slate })
	Build.Wedge(model, { Size = Vector3.new(86, 10, 13), CFrame = cf * CFrame.new(0, 32.4, -6.5) * CFrame.Angles(0, math.rad(180), 0), Color = roof, Material = Enum.Material.Slate })
	-- Окна с тёплым светом
	for _, x in { -32, -22, -12, 12, 22, 32 } do
		for _, y in { 8, 18 } do
			local win = Build.Part(model, { Size = Vector3.new(5, 6, 0.4), CFrame = cf * CFrame.new(x, y, 12.1), Color = Color3.fromRGB(255, 215, 130), Material = Enum.Material.Neon })
			Build.Part(model, { Size = Vector3.new(6, 0.6, 1), CFrame = win.CFrame * CFrame.new(0, -3.3, 0.3), Color = trim, Material = Enum.Material.Metal })
		end
	end
	-- Большая арка входа
	local door = Build.Part(model, { Size = Vector3.new(12, 16, 0.4), CFrame = cf * CFrame.new(0, 8, 12.2), Color = Color3.fromRGB(90, 220, 255), Material = Enum.Material.Neon, Transparency = 0.2 })
	Build.Light(door, Color3.fromRGB(90, 220, 255), 30, 2)
	Build.Part(model, { Size = Vector3.new(15, 2, 1.4), CFrame = cf * CFrame.new(0, 16.6, 12.4), Color = trim, Material = Enum.Material.Metal })
	bureauSign(model, cf * CFrame.new(0, 23, 12.5))
	-- Башня с куполом
	Build.Pillar(model, pos + Vector3.new(0, 0, -4), 58, 18, wall, Enum.Material.SmoothPlastic)
	Build.Pillar(model, pos + Vector3.new(0, 58, -4), 2, 20, trim, Enum.Material.Metal)
	local dome = Build.Ball(model, pos + Vector3.new(0, 62, -4), 16, Color3.fromRGB(120, 220, 255), Enum.Material.Glass, { Transparency = 0.25 })
	Build.Light(dome, Color3.fromRGB(120, 220, 255), 40, 2)
	anomalyCompass(model, pos + Vector3.new(0, 80, -4))
	-- Флажки на крыше
	for _, x in { -40, 40 } do
		Build.Part(model, { Size = Vector3.new(0.4, 10, 0.4), CFrame = cf * CFrame.new(x, 32, 0), Color = trim, Material = Enum.Material.Metal })
		Build.Part(model, { Size = Vector3.new(4, 2.4, 0.2), CFrame = cf * CFrame.new(x + 2, 35.6, 0), Color = Color3.fromRGB(255, 120, 190), Material = Enum.Material.Fabric })
	end
	return model
end

local function lampPost(parent, pos: Vector3)
	local prop = Build.Prop(parent, "Lamp", pos, 11, math.floor(pos.X + pos.Z) % 7 + 1, 0)
	if prop then
		-- у готового фонаря добавляем свой тёплый свет сверху
		local glow = Build.Part(parent, { Size = Vector3.one * 0.5, CFrame = CFrame.new(pos + Vector3.new(0, 10, 0)), Transparency = 1, CanCollide = false })
		Build.Light(glow, Color3.fromRGB(255, 210, 150), 26, 1.4)
		return
	end
	Build.Pillar(parent, pos, 9, 0.7, Color3.fromRGB(60, 55, 90), Enum.Material.Metal)
	Build.Pillar(parent, pos + Vector3.new(0, 9, 0), 0.6, 2, Color3.fromRGB(255, 205, 110), Enum.Material.Metal)
	local bulb = Build.Ball(parent, pos + Vector3.new(0, 10.4, 0), 1.8, Color3.fromRGB(255, 225, 160), Enum.Material.Neon, { CanCollide = false })
	Build.Light(bulb, Color3.fromRGB(255, 210, 150), 26, 1.4)
end

local function buildPlaza(parent, o: Vector3)
	local plaza = Build.Folder(parent, "Plaza")
	local center = o + PLAZA_CENTER
	local r = rng(2024)
	terrainIsland(center, ISLAND_RADIUS, 8)
	-- Под площадью и домиками — камень без травы, сверху пусто (трава не прорастает сквозь пол)
	local terrain = workspace.Terrain
	-- Воксели террейна — сетка 4 стада: камень кончается на -4, всё выше очищаем,
	-- иначе камень вылезает над полом площади и закрывает его серым
	terrain:FillCylinder(CFrame.new(center - Vector3.new(0, 6, 0)), 4, 97, Enum.Material.Slate)
	terrain:FillCylinder(CFrame.new(center + Vector3.new(0, 4, 0)), 16, 97, Enum.Material.Air)
	terrain:FillBlock(CFrame.new(o + Vector3.new(0, -6, 112)), Vector3.new(272, 4, 48), Enum.Material.Slate)
	terrain:FillBlock(CFrame.new(o + Vector3.new(0, 4, 112)), Vector3.new(272, 16, 48), Enum.Material.Air)
	-- Мощёная площадь с кольцами
	Build.Part(plaza, { Name = "Floor", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 190, 190), CFrame = CFrame.new(center + Vector3.new(0, -0.45, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(250, 232, 205), Material = Enum.Material.Pavement })
	-- Узорные кольца: тонкие полоски по кругу (сплошные диски заливали весь пол светом)
	for i, rad in { 34, 52, 74, 92 } do
		local neon = i % 2 == 0
		local count = math.ceil(2 * math.pi * rad / 4)
		local len = 2 * math.pi * rad / count + 0.25
		for k = 1, count do
			local a = k / count * math.pi * 2
			Build.Part(plaza, {
				Size = Vector3.new(len, 0.1, neon and 0.8 or 1.4),
				CFrame = CFrame.new(center + Vector3.new(math.cos(a) * rad, 0.07, math.sin(a) * rad)) * CFrame.Angles(0, -a + math.pi / 2, 0),
				Color = neon and Color3.fromRGB(110, 230, 255) or Color3.fromRGB(255, 200, 120),
				Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
	-- Дорожка к домикам игроков
	Build.Part(plaza, { Size = Vector3.new(14, 0.4, 60), CFrame = CFrame.new(o + Vector3.new(0, -0.2, 110)), Color = Color3.fromRGB(205, 190, 170), Material = Enum.Material.Cobblestone })
	-- Фонари по кругу
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2 + 0.26
		lampPost(plaza, o + Vector3.new(math.cos(a) * 84, 0, math.sin(a) * 84))
	end
	-- Деревья, грибы и кристаллы по краю острова
	local avoid = {
		Vector3.new(68, 0, 10), Vector3.new(-68, 0, 10), Vector3.new(-62, 0, -58), Vector3.new(62, 0, -58),
		Vector3.new(-112, 0, -58), Vector3.new(-60, 0, -100), Vector3.new(60, 0, -100), Vector3.new(112, 0, -58),
		Vector3.new(-140, 0, -20), Vector3.new(140, 0, -20), Vector3.new(0, 0, -128),
	}
	local styles = { "Green", "Blossom", "Violet", "Crystal", "Green", "Blossom" }
	local placed = 0
	for _ = 1, 140 do
		if placed >= 34 then
			break
		end
		local a = r:NextNumber() * math.pi * 2
		local d = r:NextNumber(100, ISLAND_RADIUS - 8)
		local p = o + PLAZA_CENTER + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local ok = p.Z - o.Z < 85
		for _, q in avoid do
			if (Vector3.new(p.X, 0, p.Z) - (o + q)).Magnitude < 22 then
				ok = false
			end
		end
		if ok then
			placed += 1
			if placed % 3 == 0 then
				mushroom(plaza, p, ({ Color3.fromRGB(255, 110, 200), Color3.fromRGB(110, 230, 255), Color3.fromRGB(190, 130, 255) })[placed % 3 + 1], 1.4 + r:NextNumber())
			else
				tree(plaza, p, styles[r:NextInteger(1, #styles)], r)
			end
			if placed % 4 == 0 then
				crystalCluster(plaza, p + Vector3.new(5, 0, 3), ({ Color3.fromRGB(190, 120, 255), Color3.fromRGB(110, 230, 255), Color3.fromRGB(255, 200, 90) })[placed % 3 + 1], 1.2, r)
			end
		end
	end
	-- Невидимое ограждение по краю (с проходами к мостам)
	for i = 1, 60 do
		local a = i / 60 * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * (ISLAND_RADIUS - 2), 3, math.sin(a) * (ISLAND_RADIUS - 2))
		local nearBridge = math.abs(p.Z - (o.Z - 20)) < 10 and math.abs(math.abs(p.X - o.X) - 140) < 20
		if not nearBridge then
			Build.Part(plaza, { Size = Vector3.new(17, 8, 1), CFrame = CFrame.lookAt(p, Vector3.new(center.X, p.Y, center.Z)), Transparency = 1 })
		end
	end
	-- Летающие острова вокруг
	local islands = {
		{ Vector3.new(-215, 4, -20), 22 }, { Vector3.new(215, 4, -20), 22 },
		{ Vector3.new(-150, 40, -190), 18 }, { Vector3.new(160, 55, -180), 16 }, { Vector3.new(0, 70, -260), 26 },
		{ Vector3.new(-250, 30, 120), 18 }, { Vector3.new(250, 25, 130), 20 }, { Vector3.new(-120, 85, 220), 14 },
		{ Vector3.new(130, 95, 230), 14 }, { Vector3.new(-300, 60, -110), 15 }, { Vector3.new(300, 70, -90), 15 },
	}
	for i, info in islands do
		floatingIsland(plaza, o + info[1], info[2], i * 7)
	end
	-- Мосты к двум ближним островам
	bridge(plaza, o + Vector3.new(-146, 0.2, -20), o + Vector3.new(-195, 4.2, -20))
	bridge(plaza, o + Vector3.new(146, 0.2, -20), o + Vector3.new(195, 4.2, -20))
	-- Сундуки-находки на дальних островах (украшение)
	for _, x in { -215, 215 } do
		local glow
		local prop = Build.Prop(plaza, "Chest", o + Vector3.new(x, 4, -20), 5, x > 0 and 1 or 2, x > 0 and -math.pi / 2 or math.pi / 2)
		if prop then
			glow = Build.Part(plaza, { Size = Vector3.new(3, 0.3, 2), CFrame = CFrame.new(o + Vector3.new(x, 8.5, -20)), Transparency = 1, CanCollide = false })
		else
			local chest = Build.Part(plaza, { Size = Vector3.new(4, 3, 3), CFrame = CFrame.new(o + Vector3.new(x, 5.5, -20)), Color = Color3.fromRGB(150, 95, 55), Material = Enum.Material.WoodPlanks })
			Build.Part(plaza, { Size = Vector3.new(4.2, 0.6, 3.2), CFrame = chest.CFrame * CFrame.new(0, 1.2, 0), Color = Color3.fromRGB(255, 205, 110), Material = Enum.Material.Metal })
			glow = Build.Part(plaza, { Size = Vector3.new(3.4, 0.4, 2.4), CFrame = chest.CFrame * CFrame.new(0, 1.7, 0), Color = Color3.fromRGB(255, 220, 120), Material = Enum.Material.Neon, CanCollide = false })
		end
		Build.Light(glow, Color3.fromRGB(255, 210, 120), 18, 2)
		Build.Particles(glow, "Sparkle", Color3.fromRGB(255, 225, 140), 12)
	end
	-- Главное здание и закрытые порталы в будущие миры
	bureauBuilding(plaza, o + Vector3.new(0, 0, -128))
	portalArch(plaza, o + Vector3.new(-112, 0, -58), "Мир 2: Океан в бутылке", Color3.fromRGB(90, 200, 255))
	portalArch(plaza, o + Vector3.new(-60, 0, -100), "Мир 3: Машина времени", Color3.fromRGB(255, 190, 90))
	portalArch(plaza, o + Vector3.new(60, 0, -100), "Мир 4: Затерянный рюкзак", Color3.fromRGB(120, 255, 150))
	portalArch(plaza, o + Vector3.new(112, 0, -58), "Мир 5: Перевёрнутый зонтик", Color3.fromRGB(220, 130, 255))
	-- Волшебные огоньки над площадью
	local fireflies = Build.Part(plaza, { Size = Vector3.new(220, 1, 220), CFrame = CFrame.new(center + Vector3.new(0, 7, 0)), Transparency = 1, CanCollide = false, CanQuery = false })
	Build.Particles(fireflies, "Glow", Color3.fromRGB(255, 230, 150), 40)
	return plaza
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
	buildPlaza(lobby, o)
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
	Build.Pillar(shop, (sBase * CFrame.new(0, 0, 3)).Position, 2.2, 3.6, C.Brass, Enum.Material.Metal) -- ступенька, чтобы Люми было видно из-за прилавка
	makeNpc(shop, "Люми", "Хранительница склада", sBase * CFrame.new(0, 5.2, 3), Color3.fromRGB(190, 140, 110), Color3.fromRGB(255, 160, 200), Color3.fromRGB(70, 60, 100))
	result.Prompts.Shop = prompt(counter, "Открыть", "Магазин", { OpenUI = "Shop" }, 0, 12)
	local sell = Build.Part(shop, { Size = Vector3.new(4, 3, 4), CFrame = sBase * CFrame.new(-12, 1.5, -1), Color = C.Dark, Material = Enum.Material.DiamondPlate })
	-- Красивый сундук вместо тёмного ящика
	if Build.Prop(shop, "Chest", (sBase * CFrame.new(-12, 0, -1)).Position, 3.6, 1, math.rad(-90)) then
		sell.Transparency = 1
	end
	Build.Label(sell, "📦 Сдать находки", C.Ice, 4, 7)
	result.Prompts.Sell = prompt(sell, "Сдать", "Ресурсы за монеты", { Action = "SellAll" }, 0.5, 10)

	-- Мастерская улучшений (запад)
	local lab = Build.Model(lobby, "UpgradeLab")
	local lBase = CFrame.new(o + Vector3.new(-68, 0, 10)) * CFrame.Angles(0, math.rad(90), 0)
	-- Верстак: деревянная столешница на металлических ножках
	local bench = Build.Part(lab, { Size = Vector3.new(16, 0.8, 5), CFrame = lBase * CFrame.new(0, 3.6, 0), Color = C.Wood, Material = Enum.Material.WoodPlanks })
	Build.Part(lab, { Size = Vector3.new(15, 2.6, 4), CFrame = lBase * CFrame.new(0, 1.9, 0), Color = Color3.fromRGB(70, 80, 110), Material = Enum.Material.Metal })
	for _, x in { -7, 7 } do
		Build.Part(lab, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(5.2, 1.2, 1.2), CFrame = lBase * CFrame.new(x, 3.6, 0) * CFrame.Angles(math.rad(90), 0, 0), Color = C.Brass, Material = Enum.Material.Metal })
	end
	-- Голограммы четырёх инструментов: сканер, фонарь, экстрактор, компас
	local function holoBase(i, color)
		local at = (lBase * CFrame.new(-6 + (i - 1) * 4, 6.4, 0)).Position
		local ring = Build.Part(lab, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 2.6, 2.6), CFrame = CFrame.new(at - Vector3.new(0, 1.9, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = color, Material = Enum.Material.Neon, Transparency = 0.3, CanCollide = false })
		Build.Pulse(ring, 1.5)
		local model = Build.Model(lab, "HoloTool" .. i)
		return model, at
	end
	local colors = { C.Neon, Color3.fromRGB(255, 220, 120), Color3.fromRGB(190, 140, 255), Color3.fromRGB(140, 255, 190) }
	-- 1. Сканер: ручка + круглый экран
	local m1, a1 = holoBase(1, colors[1])
	Build.Part(m1, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 0.4, 0.4), CFrame = CFrame.new(a1 - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(60, 70, 100), Material = Enum.Material.Metal, CanCollide = false })
	Build.Part(m1, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 1.6, 1.6), CFrame = CFrame.new(a1 + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, math.rad(90), 0), Color = colors[1], Material = Enum.Material.Neon, CanCollide = false })
	-- 2. Фонарь: светящийся шар в оправе
	local m2, a2 = holoBase(2, colors[2])
	local bulb = Build.Ball(m2, a2, 1.1, colors[2], Enum.Material.Neon, { CanCollide = false })
	Build.Part(m2, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.3, 1.3), CFrame = CFrame.new(a2 + Vector3.new(0, 0.75, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Brass, Material = Enum.Material.Metal, CanCollide = false })
	Build.Part(m2, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.3, 1.3), CFrame = CFrame.new(a2 - Vector3.new(0, 0.75, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Brass, Material = Enum.Material.Metal, CanCollide = false })
	Build.Light(bulb, colors[2], 10, 1.2)
	-- 3. Экстрактор: кристалл в кольце
	local m3, a3 = holoBase(3, colors[3])
	Build.Part(m3, { Size = Vector3.new(0.8, 1.8, 0.8), CFrame = CFrame.new(a3) * CFrame.Angles(0, math.rad(45), math.rad(10)), Color = colors[3], Material = Enum.Material.Neon, CanCollide = false })
	Build.Part(m3, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, 1.9, 1.9), CFrame = CFrame.new(a3) * CFrame.Angles(math.rad(70), 0, 0), Color = C.Brass, Material = Enum.Material.Metal, CanCollide = false })
	-- 4. Компас: диск со стрелкой
	local m4, a4 = holoBase(4, colors[4])
	Build.Part(m4, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 1.7, 1.7), CFrame = CFrame.new(a4) * CFrame.Angles(0, math.rad(90), 0), Color = C.Brass, Material = Enum.Material.Metal, CanCollide = false })
	Build.Part(m4, { Size = Vector3.new(0.2, 1.3, 0.1), CFrame = CFrame.new(a4 + Vector3.new(0, 0, -0.2)) * CFrame.Angles(0, 0, math.rad(30)), Color = colors[4], Material = Enum.Material.Neon, CanCollide = false })
	for i, m in { m1, m2, m3, m4 } do
		Build.Float(m, 0.35, 0.9 + i * 0.1)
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
	-- Автомат подарков: круглый корпус, а не розовый куб
	local machine = Build.Pillar(daily, dPos, 7.5, 5.6, C.Pink, Enum.Material.SmoothPlastic)
	Build.Pillar(daily, dPos + Vector3.new(0, 7.5, 0), 0.6, 6.4, C.Brass, Enum.Material.Metal)
	Build.Pillar(daily, dPos, 0.6, 6.4, C.Brass, Enum.Material.Metal)
	local slot = Build.Part(daily, { Size = Vector3.new(2.2, 1.2, 0.4), CFrame = CFrame.new(dPos + Vector3.new(0, 3, 2.75)), Color = C.Dark, Material = Enum.Material.Metal })
	Build.Part(daily, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 1.4, 1.4), CFrame = CFrame.new(dPos + Vector3.new(1.8, 5, 2.7)) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(255, 220, 90), Material = Enum.Material.Neon })
	slot.CanCollide = false
	local globe = Build.Ball(daily, dPos + Vector3.new(0, 10.5, 0), 6, Color3.fromRGB(200, 240, 255), Enum.Material.Glass, { Transparency = 0.5 })
	for i = 1, 6 do
		local gift = Build.Ball(daily, dPos + Vector3.new(math.cos(i) * 1.5, 10 + (i % 3) * 0.6, math.sin(i) * 1.5), 1.2, ({ C.Neon, Color3.fromRGB(255, 220, 90), Color3.fromRGB(140, 255, 190) })[i % 3 + 1], Enum.Material.Neon, { CanCollide = false })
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

	-- «Звёздный забег»: стартовая площадка мини-игры на время
	local rushPos = o + Vector3.new(-40, 0, 76)
	local rush = Build.Model(lobby, "StarRushPad")
	local rushBase = Build.Pillar(rush, rushPos, 1, 12, Color3.fromRGB(40, 45, 80), Enum.Material.Marble)
	local rushRing = Build.Pillar(rush, rushPos + Vector3.new(0, 1, 0), 0.2, 12.6, Color3.fromRGB(255, 215, 90), Enum.Material.Neon, { CanCollide = false })
	Build.Pulse(rushRing, 1.6)
	local rushStar = Build.Ball(rush, rushPos + Vector3.new(0, 6, 0), 2.6, Color3.fromRGB(255, 215, 90), Enum.Material.Neon, { CanCollide = false })
	for k = 0, 2 do
		Build.Part(rushStar, { Size = Vector3.new(0.4, 5, 0.4), CFrame = CFrame.new(rushPos + Vector3.new(0, 6, 0)) * CFrame.Angles(0, 0, math.rad(k * 60)), Color = Color3.fromRGB(255, 215, 90), Material = Enum.Material.Neon, CanCollide = false })
	end
	Build.Light(rushStar, Color3.fromRGB(255, 220, 140), 14, 2)
	Build.Particles(rushStar, "Sparkle", Color3.fromRGB(255, 230, 150), 8)
	Build.Label(rushBase, "⭐ ЗВЁЗДНЫЙ ЗАБЕГ", Color3.fromRGB(255, 215, 90), 10, 10)
	result.Prompts.StarRush = prompt(rushBase, "Старт!", "Собери звёзды за 45 сек", { Action = "StarRush" }, 0, 12)

	-- «Кристальная память»: 4 круглые плиты-кристалла, повтори мелодию ногами
	local memPos = o + Vector3.new(42, 0, 80)
	local mem = Build.Model(lobby, "MemoryPads")
	local memColors = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(90, 170, 255), Color3.fromRGB(110, 230, 140), Color3.fromRGB(255, 210, 80) }
	local memOffsets = { Vector3.new(-5, 0, -5), Vector3.new(5, 0, -5), Vector3.new(5, 0, 5), Vector3.new(-5, 0, 5) }
	Build.Pillar(mem, memPos, 0.6, 26, Color3.fromRGB(45, 40, 80), Enum.Material.Marble)
	result.MemoryPads = {}
	for i = 1, 4 do
		local pad = Build.Pillar(mem, memPos + memOffsets[i] + Vector3.new(0, 0.6, 0), 0.5, 7.5, memColors[i], Enum.Material.Glass, { Transparency = 0.25 })
		pad.Name = "MemoryPad" .. i
		pad:SetAttribute("PadIndex", i)
		local gem = Build.Ball(mem, memPos + memOffsets[i] + Vector3.new(0, 1.6, 0), 1.4, memColors[i], Enum.Material.Glass, { CanCollide = false, Transparency = 0.2 })
		Build.Float(gem, 0.3, 1)
		result.MemoryPads[i] = { Pad = pad, Gem = gem, Color = memColors[i] }
	end
	local memCore = Build.Pillar(mem, memPos + Vector3.new(0, 0.6, 0), 3.5, 2.4, C.Brass, Enum.Material.Metal)
	local memOrb = Build.Ball(mem, memPos + Vector3.new(0, 5.2, 0), 2, Color3.fromRGB(200, 230, 255), Enum.Material.Neon, { CanCollide = false })
	Build.Light(memOrb, Color3.fromRGB(200, 230, 255), 12, 1.4)
	Build.Label(memCore, "🎵 КРИСТАЛЬНАЯ ПАМЯТЬ", Color3.fromRGB(150, 220, 255), 6, 10)
	result.MemoryOrb = memOrb
	result.Prompts.Memory = prompt(memCore, "Играть", "Повтори мелодию кристаллов", { Action = "Memory" }, 0, 18)

	-- Информационные панели у спавна
	infoPanel(lobby, CFrame.new(o + Vector3.new(14, 0, 62)) * CFrame.Angles(0, math.rad(200), 0), "КАК ИГРАТЬ", {
		"1. Подойди к терминалу у холодильника",
		"2. Собери команду или иди один",
		"3. Исследуй ледяной мир и решай загадки",
		"4. Найди Крими и других существ!",
	})
	infoPanel(lobby, CFrame.new(o + Vector3.new(-28, 0, 20)) * CFrame.Angles(0, math.rad(120), 0), "НОВОСТИ БЮРО", {
		"Открыт мир: INSIDE THE FRIDGE",
		"Скоро: Океан в бутылке…",
		"Говорят, в холодильнике живёт дракон",
	})

	-- Секреты лобби (каждый даёт награду один раз)
	local duck = Build.Ball(lobby, o + Vector3.new(68, 13.4, 16), 1.2, Color3.fromRGB(255, 220, 60), Enum.Material.SmoothPlastic)
	Build.Ball(lobby, o + Vector3.new(68, 14.2, 15.6), 0.8, Color3.fromRGB(255, 220, 60), Enum.Material.SmoothPlastic)
	result.Prompts.SecretDuck = prompt(duck, "Пискнуть", "Резиновая утка?", { Action = "Secret", Secret = "LobbyDuck" }, 0, 6)
	local vent = Build.Part(lobby, { Size = Vector3.new(4, 3, 0.4), CFrame = CFrame.new(o + Vector3.new(-43, 1.5, -128)) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(150, 155, 165), Material = Enum.Material.DiamondPlate })
	result.Prompts.SecretVent = prompt(vent, "Заглянуть", "Вентиляция", { Action = "Secret", Secret = "LobbyVent" }, 1, 6)
	local catHolo = Build.Part(lobby, { Size = Vector3.new(1.5, 1.2, 2.2), CFrame = CFrame.new(o + Vector3.new(110, 46.8, -95)), Color = C.Neon, Material = Enum.Material.ForceField, CanCollide = false })
	Build.Float(catHolo, 0.2, 0.8)
	local catIsland = Build.Part(lobby, { Size = Vector3.new(10, 2, 10), CFrame = CFrame.new(o + Vector3.new(110, 45, -95)), Color = Color3.fromRGB(110, 200, 120), Material = Enum.Material.Grass })
	Build.Part(lobby, { Size = Vector3.new(8, 4, 8), CFrame = catIsland.CFrame * CFrame.new(0, -3, 0), Color = Color3.fromRGB(120, 105, 95), Material = Enum.Material.Rock })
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
		Build.Part(plot, { Name = "Floor", Size = Vector3.new(26, 0.6, 22), CFrame = plotCf * CFrame.new(0, 0.3, 0), Color = Color3.fromRGB(190, 150, 110), Material = Enum.Material.WoodPlanks })
		local pastel = ({ Color3.fromRGB(255, 200, 225), Color3.fromRGB(190, 225, 255), Color3.fromRGB(200, 245, 210), Color3.fromRGB(255, 235, 180) })[(i - 1) % 4 + 1]
		Build.Part(plot, { Size = Vector3.new(26, 8, 1), CFrame = plotCf * CFrame.new(0, 4, 11), Color = pastel, Material = Enum.Material.SmoothPlastic })
		Build.Wedge(plot, { Size = Vector3.new(27, 3, 3), CFrame = plotCf * CFrame.new(0, 9.5, 10) * CFrame.Angles(0, math.rad(180), 0), Color = Color3.fromRGB(110, 100, 210), Material = Enum.Material.Slate })
		if i < count then
			Build.Part(plot, { Size = Vector3.new(1, 8, 22), CFrame = plotCf * CFrame.new(14.5, 4, 0), Color = C.Brass, Material = Enum.Material.Metal, Transparency = 0.2 })
		end
		local sign = Build.Part(plot, { Name = "Sign", Size = Vector3.new(10, 2.5, 0.4), CFrame = plotCf * CFrame.new(0, 6, 10.3) * CFrame.Angles(0, math.rad(180), 0), Color = C.Dark, Material = Enum.Material.Metal })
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

	return result
end

return LobbyBuilder
