--[[
	IceWorldBuilder — первый мир "Inside the Fridge": ледяная планета.

	Пять зон с разной атмосферой (координаты — в Config/Zones):
	  Frozen Valley      — снежная долина, первые ресурсы, тотемы, следы Снежка
	  Crystal Cave       — пещера со светящимися кристаллами, совместная загадка, Крими
	  Ice Forest         — ледяные деревья, светящиеся цветы, колокольчики, Плюм
	  Frozen Lake        — скользкое озеро, ледяные фонари, реликвии подо льдом, Искрик
	  Secret Dragon Cave — тайная пещера за дверью трёх рун, дракон Борей и Фростик

	Земля и скалы — Terrain (красиво и дёшево для слабых устройств),
	объекты — детали с разными материалами, свет и частицы.
	Функция Build возвращает описание мира: точки ресурсов, загадки,
	существ, аномалии. Игровую логику к ним подключает WorldService.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Zones = require(Shared.Config.Zones)
local Pets = require(Shared.Config.Pets)
local CreatureModel = require(Shared.Logic.CreatureModel)

local IceWorldBuilder = {}

local C = {
	Snow = Color3.fromRGB(240, 248, 255),
	Ice = Color3.fromRGB(160, 225, 255),
	DeepIce = Color3.fromRGB(80, 160, 230),
	Crystal = Color3.fromRGB(110, 210, 255),
	CrystalPink = Color3.fromRGB(255, 140, 220),
	Violet = Color3.fromRGB(180, 140, 255),
	Gold = Color3.fromRGB(255, 215, 120),
	Rock = Color3.fromRGB(70, 80, 110),
	Wood = Color3.fromRGB(110, 120, 150),
}

---------------------------------------------------------------------------
-- Детали окружения
---------------------------------------------------------------------------
-- Поднимает точку из толщи снега на поверхность рельефа (чтобы ресурсы
-- и аномалии не оказались внутри холма). В пещерах точка уже в воздухе.
local function surface(pos: Vector3): Vector3
	local terrain = workspace.Terrain
	for step = 0, 40 do
		local p = pos + Vector3.new(0, step, 0)
		local region = Region3.new(p - Vector3.new(1, 0, 1), p + Vector3.new(1, 3, 1)):ExpandToGrid(4)
		local materials, occupancies = terrain:ReadVoxels(region, 4)
		local solid = false
		local size = materials.Size
		for x = 1, size.X do
			for y = 1, size.Y do
				for z = 1, size.Z do
					if materials[x][y][z] ~= Enum.Material.Air and occupancies[x][y][z] > 0.4 then
						solid = true
					end
				end
			end
		end
		if not solid then
			return p
		end
	end
	return pos
end

local function rng(seed)
	return Random.new(seed)
end

local function iceSpike(parent, pos: Vector3, height: number, tilt: number, color: Color3?)
	-- готовые ледяные кристаллы из Assets.Props/IceCrystal, если они есть
	local seed = math.floor(math.abs(pos.X * 7 + pos.Z * 13))
	local prop = Build.Prop(parent, "IceCrystal", pos - Vector3.new(0, 0.5, 0), height, seed + 1, seed * 0.61)
	if prop then
		return prop
	end
	local spike = Build.Wedge(parent, {
		Size = Vector3.new(height * 0.25, height, height * 0.35),
		CFrame = CFrame.new(pos + Vector3.new(0, height / 2 - 0.5, 0)) * CFrame.Angles(tilt, tilt * 3, tilt * 0.5),
		Color = color or C.Ice,
		Material = Enum.Material.Glass,
		Transparency = 0.2,
		Reflectance = 0.15,
	})
	return spike
end

local function crystalCluster(parent, pos: Vector3, scale: number, color: Color3, withLight: boolean)
	local model = Build.Model(parent, "CrystalCluster")
	local r = rng(math.floor(pos.X * 7 + pos.Z * 13))
	local main
	for i = 1, 5 do
		local h = (3 + r:NextNumber() * 5) * scale
		local w = (0.8 + r:NextNumber() * 0.8) * scale
		local part = Build.Part(model, {
			Size = Vector3.new(w, h, w),
			CFrame = CFrame.new(pos + Vector3.new(r:NextNumber(-1, 1) * scale, h / 2 - 0.4, r:NextNumber(-1, 1) * scale)) * CFrame.Angles(r:NextNumber(-0.4, 0.4), r:NextNumber(0, 6.28), r:NextNumber(-0.4, 0.4)),
			Color = color,
			Material = i == 1 and Enum.Material.Neon or Enum.Material.Glass,
			Transparency = i == 1 and 0.1 or 0.25,
			Reflectance = 0.2,
			CastShadow = false,
		})
		main = main or part
	end
	if withLight then
		Build.Light(main, color, 14 * scale, 1.4)
	end
	return model, main
end

-- Украшение-кристаллы: готовая 3D-модель, если есть, иначе процедурные
local function decoCrystal(parent, pos: Vector3, scale: number, color: Color3, withLight: boolean)
	local seed = math.floor(math.abs(pos.X * 3 + pos.Z * 5))
	local prop = Build.Prop(parent, "IceCrystal", pos - Vector3.new(0, 0.4, 0), (4 + seed % 4) * scale, seed, seed * 0.37)
	if prop then
		local part = prop:FindFirstChildWhichIsA("BasePart", true)
		if withLight and part then
			Build.Light(part, color, 14 * scale, 1.4)
		end
		return prop
	end
	return crystalCluster(parent, pos, scale, color, withLight)
end

-- Дерево ледяного леса: снежная ель или светящееся дерево (3D-модели), иначе процедурное
local function forestTree(parent, pos: Vector3, height: number, tint: Color3, seed: number)
	return Build.Prop(parent, seed % 3 == 0 and "GlowTree" or "SnowPine", pos - Vector3.new(0, 0.5, 0), height * (seed % 3 == 0 and 1.1 or 1.3), seed, seed * 1.3)
end

local function iceTree(parent, pos: Vector3, height: number, tint: Color3, seed: number)
	local tree = Build.Model(parent, "IceTree")
	local r = rng(seed)
	Build.Pillar(tree, pos, height, 1.6, Color3.fromRGB(190, 210, 240), Enum.Material.Glacier)
	for i = 1, 4 do
		local y = height * (0.45 + i * 0.12)
		local a = r:NextNumber(0, math.pi * 2)
		local len = 3 + r:NextNumber() * 3
		Build.Part(tree, { Size = Vector3.new(0.6, 0.6, len), CFrame = CFrame.new(pos + Vector3.new(0, y, 0)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -len / 2) * CFrame.Angles(0.4, 0, 0), Color = Color3.fromRGB(200, 220, 250), Material = Enum.Material.Glacier })
	end
	for i = 1, 3 do
		local size = (6 - i) * 1.4
		local leaf = Build.Ball(tree, pos + Vector3.new(r:NextNumber(-1.5, 1.5), height + i * 1.6 - 1, r:NextNumber(-1.5, 1.5)), size, tint, Enum.Material.Glass, { Transparency = 0.25, CastShadow = false })
		if i == 2 then
			Build.Light(leaf, tint, 12, 0.7)
		end
	end
	return tree
end

local function glowPlant(parent, pos: Vector3, color: Color3)
	local plant = Build.Model(parent, "GlowPlant")
	for i = 1, 3 do
		local a = i * 2.1
		Build.Part(plant, { Size = Vector3.new(0.2, 1.6, 0.2), CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 0.4, 0.8, math.sin(a) * 0.4)) * CFrame.Angles(math.cos(a) * 0.3, 0, math.sin(a) * 0.3), Color = Color3.fromRGB(150, 200, 230), Material = Enum.Material.Glass, CanCollide = false })
		local bulb = Build.Ball(plant, pos + Vector3.new(math.cos(a) * 0.7, 1.7, math.sin(a) * 0.7), 0.6, color, Enum.Material.Neon, { CanCollide = false })
		Build.Pulse(bulb, 0.6 + i * 0.2)
	end
	return plant
end

local function sign(parent, pos: Vector3, lookAt: Vector3, text: string)
	Build.Part(parent, { Size = Vector3.new(0.5, 5, 0.5), CFrame = CFrame.new(pos + Vector3.new(0, 2.5, 0)), Color = C.Wood, Material = Enum.Material.Wood })
	local board = Build.Part(parent, { Size = Vector3.new(6, 1.6, 0.3), CFrame = CFrame.lookAt(pos + Vector3.new(0, 4.6, 0), Vector3.new(lookAt.X, pos.Y + 4.6, lookAt.Z)), Color = Color3.fromRGB(90, 70, 60), Material = Enum.Material.Wood })
	Build.Label(board, text, C.Snow, 1.8, 6)
end

---------------------------------------------------------------------------
-- Узлы ресурсов
---------------------------------------------------------------------------
local nodeCounter = 0
local function resourceNode(world, parent, itemId: string, pos: Vector3, hardness: number, respawn: number)
	nodeCounter += 1
	pos = surface(pos)
	local look = {
		SnowShard = { C.Snow, Enum.Material.Glass, Vector3.new(1.6, 2.4, 1.6) },
		GlowCrystal = { C.Crystal, Enum.Material.Neon, Vector3.new(1.4, 3.2, 1.4) },
		FrostBloom = { C.Violet, Enum.Material.Neon, Vector3.new(1.2, 1.2, 1.2) },
		IceBerry = { Color3.fromRGB(255, 120, 170), Enum.Material.SmoothPlastic, Vector3.new(0.9, 0.9, 0.9) },
	}
	local info = look[itemId]
	local model = Build.Model(parent, "Node_" .. itemId)
	local main
	if itemId == "IceBerry" then
		-- Ягодный кустик
		Build.Ball(model, pos + Vector3.new(0, 1, 0), 3, Color3.fromRGB(170, 210, 240), Enum.Material.Glacier, { CanCollide = false })
		for i = 1, 5 do
			local a = i * 1.25
			local berry = Build.Ball(model, pos + Vector3.new(math.cos(a) * 1.2, 1.6 + (i % 2) * 0.4, math.sin(a) * 1.2), 0.7, info[1], Enum.Material.Neon, { CanCollide = false })
			main = main or berry
		end
	elseif itemId == "FrostBloom" then
		local plant = glowPlant(model, pos, info[1])
		main = Build.Ball(model, pos + Vector3.new(0, 2.1, 0), 1, info[1], Enum.Material.Neon, { CanCollide = false })
		plant.Parent = model
	else
		-- Сначала красивая готовая модель кристалла, иначе кристаллы из деталей
		local seed = math.floor(math.abs(pos.X * 5 + pos.Z * 11))
		local prop = Build.Prop(model, itemId == "GlowCrystal" and "Crystal" or "IceCrystal", pos, (hardness >= 2 and 5 or 3.6), seed + 1, seed * 0.7)
		if prop then
			main = prop:FindFirstChildWhichIsA("BasePart", true)
			if main then
				Build.Particles(main, "Sparkle", hardness >= 2 and C.CrystalPink or info[1], 4)
				if itemId == "GlowCrystal" then
					Build.Light(main, info[1], 10, 1.2)
				end
			end
		end
		if not main then
			local _, crystal = crystalCluster(model, pos, hardness >= 2 and 1.1 or 0.7, hardness >= 2 and C.CrystalPink or info[1], itemId == "GlowCrystal")
			main = crystal
		end
	end
	local promptPart = Build.Part(model, { Name = "PromptPart", Size = Vector3.new(2, 2, 2), CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)), Transparency = 1, CanCollide = false })
	local prompt = Build.Prompt(promptPart, "Добыть", (hardness >= 2 and "Прочный " or "") .. (itemId == "IceBerry" and "Ледяные ягоды" or itemId == "FrostBloom" and "Морозоцвет" or itemId == "GlowCrystal" and "Светящийся кристалл" or "Снежный осколок"), 1.2, 9)
	prompt:SetAttribute("Harvest", true)
	prompt:SetAttribute("Hardness", hardness)
	local node = { Id = "N" .. nodeCounter, ItemId = itemId, Hardness = hardness, Respawn = respawn, Model = model, Prompt = prompt, Position = pos, Available = true }
	table.insert(world.Nodes, node)
	return node
end

local anomalyCounter = 0
local function anomaly(world, pos: Vector3, kind: string, reward, label: string?)
	anomalyCounter += 1
	pos = surface(pos)
	local a = { Id = "A" .. anomalyCounter, Position = pos, Kind = kind, Reward = reward, Label = label }
	table.insert(world.Anomalies, a)
	return a
end

local function totem(parent, pos: Vector3, color: Color3, index: number)
	local model = Build.Model(parent, "Totem" .. index)
	Build.Pillar(model, pos, 1, 5, C.Rock, Enum.Material.Slate)
	local column = Build.Part(model, { Size = Vector3.new(3, 7, 3), CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0)), Color = Color3.fromRGB(190, 220, 245), Material = Enum.Material.Glacier })
	local rune = Build.Part(model, { Name = "Rune", Size = Vector3.new(1.6, 1.6, 0.2), CFrame = column.CFrame * CFrame.new(0, 1.2, -1.55), Color = color, Material = Enum.Material.Neon, Transparency = 0.6, CanCollide = false })
	local orb = Build.Ball(model, pos + Vector3.new(0, 9.2, 0), 1.8, color, Enum.Material.Neon, { Transparency = 0.6, CanCollide = false })
	local light = Build.Light(orb, color, 16, 0)
	local p = Build.Prompt(column, "Коснуться", "Тотем " .. index, 0, 9)
	return { Model = model, Rune = rune, Orb = orb, Light = light, Prompt = p, Color = color, Index = index }
end

local function cage(parent, center: Vector3, size: number)
	local model = Build.Model(parent, "IceCage")
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		Build.Part(model, { Size = Vector3.new(0.7, size, 0.7), CFrame = CFrame.new(center + Vector3.new(math.cos(a) * size * 0.38, size / 2, math.sin(a) * size * 0.38)), Color = C.Ice, Material = Enum.Material.Glass, Transparency = 0.15 })
	end
	local top = Build.Part(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, size * 0.9, size * 0.9), CFrame = CFrame.new(center + Vector3.new(0, size, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Ice, Material = Enum.Material.Glass, Transparency = 0.15 })
	Build.Particles(top, "Sparkle", C.Ice, 6)
	return model
end

local function placeCreature(parent, petId: string, cf: CFrame, scale: number?)
	local def = Pets.Get(petId)
	local creature = CreatureModel.Build(petId, def, Pets.ResolveForm(petId, "Base"), scale or 1)
	creature.Name = "Wild_" .. petId
	creature:PivotTo(cf)
	creature:SetAttribute("WildPet", petId)
	CollectionService:AddTag(creature, "WildCreature")
	creature.Parent = parent
	Build.Float(creature, 0.4, 0.3)
	return creature
end

---------------------------------------------------------------------------
-- Зоны
---------------------------------------------------------------------------
local function buildValley(world, folder, o: Vector3)
	local terrain = workspace.Terrain
	local z = o + Zones.List.FrozenValley.Offset
	local valley = Build.Folder(folder, "FrozenValley")
	local r = rng(1)
	-- Холмы по краям
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		local dist = 115 + r:NextNumber() * 30
		terrain:FillBall(z + Vector3.new(math.cos(a) * dist, -6, math.sin(a) * dist * 0.8), 22 + r:NextNumber() * 14, Enum.Material.Snow)
	end
	-- Невысокие холмики внутри
	for _, p in { Vector3.new(-40, -3, 20), Vector3.new(50, -4, 40), Vector3.new(30, -5, -50), Vector3.new(-70, -4, -20) } do
		terrain:FillBall(z + p, 10, Enum.Material.Snow)
	end
	-- Ледяные дорожки к другим зонам
	for _, target in { "CrystalCave", "IceForest", "FrozenLake" } do
		local to = o + Zones.List[target].Offset
		local mid = (z + to) / 2
		local dir = (to - z)
		local pathCf = CFrame.lookAt(Vector3.new(mid.X, o.Y - 0.6, mid.Z), Vector3.new(to.X, o.Y - 0.6, to.Z))
		-- Расчищаем коридор сквозь холмы, затем кладём ледяную дорожку
		terrain:FillBlock(pathCf * CFrame.new(0, 11, 0), Vector3.new(14, 20, dir.Magnitude), Enum.Material.Air)
		terrain:FillBlock(pathCf, Vector3.new(8, 2, dir.Magnitude), Enum.Material.Glacier)
		sign(valley, z + dir.Unit * 34 + Vector3.new(4, 0, 0), to, "→ " .. Zones.List[target].LocalName)
	end
	-- Ледяные шипы и глыбы
	for i = 1, 26 do
		local p = z + Vector3.new(r:NextNumber(-110, 110), 0, r:NextNumber(-100, 90))
		if (p - (z + Vector3.new(0, 0, 60))).Magnitude > 25 then
			iceSpike(valley, p, 4 + r:NextNumber() * 9, r:NextNumber(-0.25, 0.25), i % 5 == 0 and C.CrystalPink or nil)
		end
	end
	-- Цветные светящиеся кристаллы и парящие льдинки — чтобы долина не была просто белой
	local palette = { C.Crystal, C.CrystalPink, C.Violet, Color3.fromRGB(255, 210, 110) }
	for i = 1, 16 do
		local p = z + Vector3.new(r:NextNumber(-120, 120), 0, r:NextNumber(-110, 100))
		if (p - (z + Vector3.new(0, 0, 60))).Magnitude > 22 then
			decoCrystal(valley, surface(p), 0.8 + r:NextNumber() * 0.9, palette[i % #palette + 1], i % 2 == 0)
		end
	end
	-- Снежные ели и светящиеся деревья по краю долины (не на дорожках)
	local pathAngles = {}
	for _, target in { "CrystalCave", "IceForest", "FrozenLake" } do
		local d = Zones.List[target].Offset - Zones.List.FrozenValley.Offset
		table.insert(pathAngles, math.atan2(d.Z, d.X))
	end
	for i = 1, 18 do
		local a = i / 18 * math.pi * 2 + r:NextNumber(-0.1, 0.1)
		local clear = true
		for _, pa in pathAngles do
			local diff = math.abs((a - pa + math.pi) % (2 * math.pi) - math.pi)
			if diff < 0.3 then
				clear = false
			end
		end
		local p = z + Vector3.new(math.cos(a), 0, math.sin(a)) * (100 + r:NextNumber() * 25)
		if clear and (p - (z + Vector3.new(0, 0, 70))).Magnitude > 30 then
			forestTree(valley, surface(p), 14 + r:NextNumber() * 10, C.Crystal, i)
		end
	end
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		local shard = Build.Part(valley, { Size = Vector3.new(3 + r:NextNumber() * 4, 6 + r:NextNumber() * 8, 3 + r:NextNumber() * 4), CFrame = CFrame.new(z + Vector3.new(math.cos(a) * 90, 45 + r:NextNumber() * 30, math.sin(a) * 80)) * CFrame.Angles(r:NextNumber(), r:NextNumber(), r:NextNumber()), Color = palette[i % #palette + 1], Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false })
		Build.Float(shard, 2, 0.15)
		Build.Light(shard, palette[i % #palette + 1], 20, 1)
	end
	-- Портал прибытия/возвращения — огромная светящаяся "дверца холодильника"
	local arrival = z + Vector3.new(0, 0, 70)
	local frame = Build.Model(valley, "ReturnPortal")
	for _, x in { -6, 6 } do
		Build.Part(frame, { Size = Vector3.new(1.5, 14, 1.5), CFrame = CFrame.new(arrival + Vector3.new(x, 7, 0)), Color = Color3.fromRGB(240, 235, 220), Material = Enum.Material.SmoothPlastic })
	end
	Build.Part(frame, { Size = Vector3.new(13.5, 1.5, 1.5), CFrame = CFrame.new(arrival + Vector3.new(0, 14, 0)), Color = Color3.fromRGB(240, 235, 220), Material = Enum.Material.SmoothPlastic })
	local portal = Build.Part(frame, { Name = "PortalSurface", Size = Vector3.new(10.5, 12.5, 0.3), CFrame = CFrame.new(arrival + Vector3.new(0, 7, 0)), Color = Color3.fromRGB(120, 220, 255), Material = Enum.Material.ForceField, CanCollide = false })
	Build.Light(portal, Color3.fromRGB(120, 220, 255), 24, 2.5)
	Build.Particles(portal, "Sparkle", Color3.fromRGB(180, 240, 255), 14)
	local exitPrompt = Build.Prompt(portal, "Вернуться в Бюро", "Портал домой", 1, 12)
	world.ExitPrompt = exitPrompt
	world.Spawn = CFrame.lookAt(arrival + Vector3.new(0, 3, -10), z + Vector3.new(0, 3, 0))
	Build.Label(portal, "🏠 Портал в Бюро", C.Snow, 9, 9)

	-- Ресурсы
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		resourceNode(world, valley, "SnowShard", z + Vector3.new(math.cos(a) * (35 + (i % 3) * 18), 0, math.sin(a) * (30 + (i % 4) * 15)), 1, 25)
	end
	for _, p in { Vector3.new(-55, 0, 45), Vector3.new(60, 0, 15), Vector3.new(-20, 0, -70), Vector3.new(85, 0, -60) } do
		resourceNode(world, valley, "IceBerry", z + p, 1, 40)
	end
	-- Аномалии для сканера
	anomaly(world, z + Vector3.new(-25, 1, 10), "Common", { Items = { AnomalySample = 1 }, Coins = 10 }, "Тёплый снег")
	anomaly(world, z + Vector3.new(40, 1, -20), "Common", { Items = { AnomalySample = 1 }, Coins = 10 }, "Мерцающий сугроб")
	anomaly(world, z + Vector3.new(-80, 1, -60), "Common", { Items = { AnomalySample = 1 }, Coins = 15 }, "Поющий лёд")
	anomaly(world, z + Vector3.new(95, 1, 30), "Rare", { Items = { AnomalySample = 2 }, Crystals = 1 }, "Звёздная пыль")
	anomaly(world, z + Vector3.new(-100, 1, 50), "Secret", { Crystals = 3, Coins = 50 }, "Капсула времени Бюро")

	-- Загадка тотемов: открывает вход в Crystal Cave
	local totemColors = { C.Crystal, C.CrystalPink, C.Gold, Color3.fromRGB(140, 255, 190) }
	local totems = {}
	local totemCenter = z + Vector3.new(-80, 0, -10)
	for i = 1, 4 do
		local a = (i - 1) / 4 * math.pi * 2 + math.pi / 4
		table.insert(totems, totem(valley, totemCenter + Vector3.new(math.cos(a) * 14, 0, math.sin(a) * 14), totemColors[i], i))
	end
	local hint = Build.Part(valley, { Name = "TotemHint", Size = Vector3.new(4, 3, 4), CFrame = CFrame.new(totemCenter + Vector3.new(0, 1.5, 0)), Color = Color3.fromRGB(60, 70, 110), Material = Enum.Material.Slate })
	local hintOrb = Build.Ball(valley, totemCenter + Vector3.new(0, 5, 0), 2.6, C.Snow, Enum.Material.Neon, { CanCollide = false, Transparency = 0.3 })
	Build.Float(hintOrb, 0.4, 0)
	local hintPrompt = Build.Prompt(hint, "Показать порядок", "Древний камень", 0, 10)
	Build.Label(hint, "Запомни порядок огней!", C.Snow, 7, 8)
	world.Puzzles.TotemSequence = { Totems = totems, HintPrompt = hintPrompt, HintOrb = hintOrb, Sequence = { 3, 1, 4, 2 } }

	-- Следы Снежка: три подсказки ведут к снежному холму
	local clues = {}
	local trail = { Vector3.new(30, 0, 20), Vector3.new(55, 0, -5), Vector3.new(75, 0, -30) }
	for i, p in trail do
		local footprint = Build.Part(valley, { Size = Vector3.new(2.2, 0.1, 1.4), CFrame = CFrame.new(z + p + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, i * 0.6, 0), Color = Color3.fromRGB(140, 190, 240), Material = Enum.Material.Neon, Transparency = 0.4, CanCollide = false })
		Build.Pulse(footprint, 1.2)
		local promptPart = Build.Part(valley, { Size = Vector3.new(3, 2, 3), CFrame = CFrame.new(z + p + Vector3.new(0, 1, 0)), Transparency = 1, CanCollide = false })
		table.insert(clues, Build.Prompt(promptPart, "Изучить следы", "Маленькие следы", 0, 8))
	end
	local hillPos = z + Vector3.new(92, 0, -45)
	terrain:FillBall(hillPos + Vector3.new(0, -2, 0), 7, Enum.Material.Snow)
	local snezhok = placeCreature(valley, "Snezhok", CFrame.new(hillPos + Vector3.new(0, 6.5, 0)) * CFrame.Angles(0, math.rad(200), 0), 1.2)
	local hillPart = Build.Part(valley, { Size = Vector3.new(6, 4, 6), CFrame = CFrame.new(hillPos + Vector3.new(0, 4, 0)), Transparency = 1, CanCollide = false })
	local hillPrompt = Build.Prompt(hillPart, "Позвать", "Кто-то в сугробе", 1, 10)
	world.Creatures.Snezhok = { Model = snezhok, Prompt = hillPrompt, Clues = clues, NeedsClues = true }

	-- Снег в воздухе
	local snow = Build.Part(valley, { Size = Vector3.new(260, 1, 260), CFrame = CFrame.new(z + Vector3.new(0, 70, 0)), Transparency = 1, CanCollide = false, CanQuery = false })
	Build.Particles(snow, "Snow", C.Snow, 40)
end

local function buildCave(world, folder, o: Vector3)
	local terrain = workspace.Terrain
	local z = o + Zones.List.CrystalCave.Offset
	local cave = Build.Folder(folder, "CrystalCave")
	-- Скальный массив и полость внутри
	terrain:FillBlock(CFrame.new(z + Vector3.new(0, 20, 0)), Vector3.new(170, 50, 150), Enum.Material.Rock)
	terrain:FillBall(z + Vector3.new(0, 45, 0), 70, Enum.Material.Rock)
	terrain:FillBlock(CFrame.new(z + Vector3.new(0, 16, 0)), Vector3.new(150, 32, 130), Enum.Material.Air)
	for _, p in { Vector3.new(-40, 18, -30), Vector3.new(35, 20, 30), Vector3.new(0, 22, 0) } do
		terrain:FillBall(z + p, 24, Enum.Material.Air)
	end
	-- Пол: ровный тёмный камень
	terrain:FillBlock(CFrame.new(z + Vector3.new(0, -2, 0)), Vector3.new(150, 4, 130), Enum.Material.Slate)
	-- Внутренняя стена отделяет зал резонанса и камеру Крими
	terrain:FillBlock(CFrame.new(z + Vector3.new(-30, 16, 0)), Vector3.new(6, 32, 130), Enum.Material.Rock)
	terrain:FillBlock(CFrame.new(z + Vector3.new(-30, 6, 0)), Vector3.new(8, 12, 14), Enum.Material.Air) -- проход
	-- Вход со стороны долины (восток)
	local entrance = z + Vector3.new(78, 0, 20)
	terrain:FillBlock(CFrame.new(entrance + Vector3.new(0, 7, 0)), Vector3.new(24, 14, 16), Enum.Material.Air)
	terrain:FillBlock(CFrame.new(entrance + Vector3.new(0, -2, 0)), Vector3.new(26, 4, 18), Enum.Material.Slate)
	-- Коридор от входа наружу (сквозь скалу)
	terrain:FillBlock(CFrame.new(entrance + Vector3.new(14, 7, 0)), Vector3.new(16, 14, 16), Enum.Material.Air)
	-- Ледяная стена, которую открывает загадка тотемов
	local iceWall = Build.Part(cave, { Name = "IceWall", Size = Vector3.new(2, 14, 16), CFrame = CFrame.new(entrance + Vector3.new(10, 7, 0)), Color = C.Ice, Material = Enum.Material.Glass, Transparency = 0.25, Reflectance = 0.2 })
	Build.Light(iceWall, C.Crystal, 20, 1.5)
	Build.Label(iceWall, "❄ Запечатано: зажги тотемы в долине", C.Snow, 9, 10)
	world.Puzzles.TotemSequence.Door = iceWall

	-- Кристаллы-ресурсы (часть — прочные, нужен экстрактор 2 уровня)
	local r = rng(2)
	for i = 1, 12 do
		local p = z + Vector3.new(r:NextNumber(-20, 65), 0, r:NextNumber(-55, 55))
		resourceNode(world, cave, "GlowCrystal", p, i % 4 == 0 and 2 or 1, 35)
	end
	-- Декоративные гигантские кристаллы и сталактиты
	for i = 1, 18 do
		local p = z + Vector3.new(r:NextNumber(-70, 70), 0, r:NextNumber(-60, 60))
		decoCrystal(cave, p, 1.4 + r:NextNumber() * 1.4, i % 3 == 0 and C.CrystalPink or (i % 3 == 1 and C.Crystal or C.Violet), i % 2 == 0)
	end
	for i = 1, 16 do
		local p = z + Vector3.new(r:NextNumber(-70, 70), 30, r:NextNumber(-60, 60))
		Build.Wedge(cave, { Size = Vector3.new(2, 8 + r:NextNumber() * 6, 2.4), CFrame = CFrame.new(p) * CFrame.Angles(math.rad(180), r:NextNumber(0, 6), 0), Color = C.Ice, Material = Enum.Material.Glass, Transparency = 0.3, CastShadow = false })
	end
	-- Тёмная ниша с руной (нужен включённый фонарь)
	local nichePos = z + Vector3.new(30, 0, -58)
	terrain:FillBlock(CFrame.new(nichePos + Vector3.new(0, 5, -6)), Vector3.new(12, 10, 12), Enum.Material.Air)
	local runeValley = Build.Part(cave, { Name = "DarkRune", Size = Vector3.new(1.6, 2.2, 0.4), CFrame = CFrame.new(nichePos + Vector3.new(0, 2.5, -8)), Color = C.Crystal, Material = Enum.Material.Neon, Transparency = 0.7 })
	local runePrompt = Build.Prompt(runeValley, "Взять руну", "Что-то блестит в темноте", 0.5, 8)
	runePrompt:SetAttribute("NeedsLantern", true)
	world.Runes.Cave = { Prompt = runePrompt, Part = runeValley }

	-- Совместная загадка: кристаллы резонанса
	local hall = z + Vector3.new(0, 0, 0)
	local crystals = {}
	for i = 1, 4 do
		local a = (i - 1) / 4 * math.pi * 2
		local pos = hall + Vector3.new(math.cos(a) * 16, 0, math.sin(a) * 16)
		local base = Build.Pillar(cave, pos, 1.2, 6, Color3.fromRGB(50, 60, 90), Enum.Material.Slate)
		local crystal = Build.Part(cave, { Name = "Resonance" .. i, Size = Vector3.new(2.4, 6, 2.4), CFrame = CFrame.new(pos + Vector3.new(0, 4.4, 0)) * CFrame.Angles(0, math.rad(45), 0), Color = Color3.fromRGB(80, 110, 160), Material = Enum.Material.Glass, Transparency = 0.2 })
		local light = Build.Light(crystal, C.Crystal, 18, 0)
		local p = Build.Prompt(base, "Зарядить", "Кристалл резонанса " .. i, 0.4, 9)
		table.insert(crystals, { Part = crystal, Light = light, Prompt = p })
	end
	local beamCenter = Build.Part(cave, { Name = "ResonanceCore", Size = Vector3.one * 3, CFrame = CFrame.new(hall + Vector3.new(0, 10, 0)), Color = C.Crystal, Material = Enum.Material.Neon, Transparency = 0.7, CanCollide = false })
	Build.Float(beamCenter, 0.5, 1)
	sign(cave, hall + Vector3.new(22, 0, 8), hall, "Кристаллы зажигаются вместе!")
	-- Дверь в камеру Крими
	local kreemiDoor = Build.Part(cave, { Name = "KreemiDoor", Size = Vector3.new(3, 12, 14), CFrame = CFrame.new(z + Vector3.new(-30, 6, 0)), Color = C.DeepIce, Material = Enum.Material.Glass, Transparency = 0.2 })
	Build.Light(kreemiDoor, C.DeepIce, 16, 1)
	world.Puzzles.Resonance = { Crystals = crystals, Core = beamCenter, Door = kreemiDoor }

	-- Камера Крими: КРИМИ в ледяной ловушке
	local chamber = z + Vector3.new(-55, 0, 0)
	decoCrystal(cave, chamber + Vector3.new(-12, 0, -10), 1.6, C.CrystalPink, true)
	decoCrystal(cave, chamber + Vector3.new(-12, 0, 12), 1.6, C.Crystal, true)
	local trap = cage(cave, chamber, 8)
	local kreemi = placeCreature(cave, "Kreemi", CFrame.new(chamber + Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.rad(90), 0), 1.3)
	local freePart = Build.Part(cave, { Size = Vector3.new(6, 6, 6), CFrame = CFrame.new(chamber + Vector3.new(0, 3, 0)), Transparency = 1, CanCollide = false })
	local freePrompt = Build.Prompt(freePart, "Разморозить", "Крими в ловушке!", 2.5, 12)
	world.Creatures.Kreemi = { Model = kreemi, Prompt = freePrompt, Cage = trap }

	-- Кристаллик: тайный кристаллический гул (редкая аномалия сканера)
	local kristallikPos = z + Vector3.new(55, 0, -40)
	local kristallik = placeCreature(cave, "Kristallik", CFrame.new(kristallikPos + Vector3.new(0, 3, 0)), 1)
	local kPart = Build.Part(cave, { Size = Vector3.new(5, 5, 5), CFrame = CFrame.new(kristallikPos + Vector3.new(0, 3, 0)), Transparency = 1, CanCollide = false })
	local kPrompt = Build.Prompt(kPart, "Подружиться", "Звенящий кристалл", 1, 9)
	world.Creatures.Kristallik = { Model = kristallik, Prompt = kPrompt, NeedsAnomaly = "KristallikHum" }
	local hum = anomaly(world, kristallikPos + Vector3.new(0, 1, 0), "Rare", { Coins = 20 }, "Кристаллический гул")
	hum.Unlocks = "KristallikHum"
	anomaly(world, z + Vector3.new(40, 1, 40), "Common", { Items = { AnomalySample = 1 }, Coins = 15 }, "Эхо пещеры")
end

local function buildForest(world, folder, o: Vector3)
	local terrain = workspace.Terrain
	local z = o + Zones.List.IceForest.Offset
	local forest = Build.Folder(folder, "IceForest")
	local r = rng(3)
	-- Холмистая земля леса
	for i = 1, 8 do
		terrain:FillBall(z + Vector3.new(r:NextNumber(-80, 80), -8, r:NextNumber(-80, 80)), 14 + r:NextNumber() * 8, Enum.Material.Snow)
	end
	-- Деревья
	local tints = { C.Violet, C.Crystal, C.CrystalPink, Color3.fromRGB(140, 255, 210) }
	for i = 1, 30 do
		local p = z + Vector3.new(r:NextNumber(-95, 95), 0, r:NextNumber(-95, 95))
		if (p - z).Magnitude > 18 then
			local h = 12 + r:NextNumber() * 14
			if not forestTree(forest, p, h, tints[i % 4 + 1], i) then
				iceTree(forest, p, h, tints[i % 4 + 1], i)
			end
		end
	end
	for i = 1, 24 do
		glowPlant(forest, z + Vector3.new(r:NextNumber(-90, 90), 0, r:NextNumber(-90, 90)), tints[i % 4 + 1])
	end
	for i = 1, 10 do
		resourceNode(world, forest, "FrostBloom", z + Vector3.new(r:NextNumber(-80, 80), 0, r:NextNumber(-80, 80)), 1, 30)
	end
	for i = 1, 4 do
		resourceNode(world, forest, "IceBerry", z + Vector3.new(r:NextNumber(-70, 70), 0, r:NextNumber(-70, 70)), 1, 40)
	end
	-- Колокольчики эха: позвонить во все три за 8 секунд
	local bells = {}
	local bellSpots = { Vector3.new(-30, 0, 20), Vector3.new(25, 0, 30), Vector3.new(0, 0, -30) }
	for i, p in bellSpots do
		local pos = z + p
		Build.Part(forest, { Size = Vector3.new(0.6, 8, 0.6), CFrame = CFrame.new(pos + Vector3.new(0, 4, 0)), Color = C.Wood, Material = Enum.Material.Wood })
		Build.Part(forest, { Size = Vector3.new(4, 0.6, 0.6), CFrame = CFrame.new(pos + Vector3.new(1.5, 8, 0)), Color = C.Wood, Material = Enum.Material.Wood })
		local bell = Build.Ball(forest, pos + Vector3.new(3, 6.8, 0), 2.2, C.Gold, Enum.Material.Metal, { Reflectance = 0.3 })
		local light = Build.Light(bell, C.Gold, 14, 0)
		local p2 = Build.Prompt(bell, "Позвонить", "Колокольчик эха " .. i, 0, 10)
		table.insert(bells, { Part = bell, Light = light, Prompt = p2 })
	end
	-- Тайная тропа к дереву-дому (появляется после загадки)
	local platforms = {}
	local treeHouse = z + Vector3.new(70, 0, -70)
	iceTree(forest, treeHouse, 34, C.Violet, 999)
	for i = 1, 8 do
		local t = i / 8
		local pos = z + Vector3.new(10, 0, -20):Lerp(treeHouse - z + Vector3.new(-6, 0, 6), t) + Vector3.new(0, 3 + i * 3.6, 0)
		local plat = Build.Part(forest, { Name = "SecretStep" .. i, Size = Vector3.new(5, 1, 5), CFrame = CFrame.new(pos), Color = C.Ice, Material = Enum.Material.Glass, Transparency = 1, CanCollide = false })
		table.insert(platforms, plat)
	end
	local deck = Build.Part(forest, { Size = Vector3.new(14, 1, 14), CFrame = CFrame.new(treeHouse + Vector3.new(0, 31, 0)), Color = Color3.fromRGB(170, 190, 230), Material = Enum.Material.WoodPlanks })
	Build.Light(deck, C.Violet, 20, 1)
	local plum = placeCreature(forest, "Plum", CFrame.new(treeHouse + Vector3.new(3, 34, 3)), 1.1)
	local plumPart = Build.Part(forest, { Size = Vector3.new(5, 5, 5), CFrame = CFrame.new(treeHouse + Vector3.new(3, 34, 3)), Transparency = 1, CanCollide = false })
	world.Creatures.Plum = { Model = plum, Prompt = Build.Prompt(plumPart, "Погладить", "Плюм", 0.8, 9) }
	local runeForest = Build.Part(forest, { Name = "ForestRune", Size = Vector3.new(1.6, 2.2, 0.4), CFrame = CFrame.new(treeHouse + Vector3.new(-4, 33, -3)), Color = C.Violet, Material = Enum.Material.Neon })
	Build.Float(runeForest, 0.3, 1)
	world.Runes.Forest = { Prompt = Build.Prompt(runeForest, "Взять руну", "Руна дракона", 0.5, 8), Part = runeForest }
	world.Puzzles.Bells = { Bells = bells, Steps = platforms }
	anomaly(world, z + Vector3.new(-60, 1, -50), "Common", { Items = { AnomalySample = 1 }, Coins = 15 }, "Шёпот деревьев")
	anomaly(world, z + Vector3.new(80, 1, 60), "Rare", { Items = { AnomalySample = 2 }, Crystals = 1 }, "Корень-светлячок")
	anomaly(world, z + Vector3.new(-85, 1, 75), "Secret", { Crystals = 4, Coins = 60 }, "Забытая палатка исследователя")
end

local function buildLake(world, folder, o: Vector3)
	local terrain = workspace.Terrain
	local z = o + Zones.List.FrozenLake.Offset
	local lake = Build.Folder(folder, "FrozenLake")
	-- Чаша озера: лёд чуть ниже снега
	terrain:FillCylinder(CFrame.new(z + Vector3.new(0, -1, 0)), 4, 95, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(z + Vector3.new(0, -2.5, 0)), 3, 95, Enum.Material.Ice)
	terrain:FillBall(z + Vector3.new(0, -9, 0), 18, Enum.Material.Snow) -- центральный остров
	local r = rng(4)
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		terrain:FillBall(z + Vector3.new(math.cos(a) * 112, -6, math.sin(a) * 112), 18, Enum.Material.Snow)
	end
	-- Торосы и вмёрзшие глыбы (препятствия на скользком льду)
	for i = 1, 16 do
		local p = z + Vector3.new(r:NextNumber(-75, 75), -1, r:NextNumber(-75, 75))
		if (p - z).Magnitude > 22 then
			iceSpike(lake, p, 3 + r:NextNumber() * 5, r:NextNumber(-0.5, 0.5), C.DeepIce)
		end
	end
	-- Ледяные фонари: стоять на плитах (или зажечь и успеть за 20 секунд)
	local plates = {}
	for i = 1, 4 do
		local a = (i - 1) / 4 * math.pi * 2 + math.pi / 4
		local pos = z + Vector3.new(math.cos(a) * 60, -1, math.sin(a) * 60)
		local plate = Build.Part(lake, { Name = "LanternPlate" .. i, Size = Vector3.new(6, 0.6, 6), CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)), Color = Color3.fromRGB(70, 110, 160), Material = Enum.Material.DiamondPlate })
		local post = Build.Part(lake, { Size = Vector3.new(1, 6, 1), CFrame = CFrame.new(pos + Vector3.new(0, 3.6, 3.5)), Color = Color3.fromRGB(200, 220, 240), Material = Enum.Material.Glacier })
		local flame = Build.Ball(lake, pos + Vector3.new(0, 7.2, 3.5), 1.8, C.DeepIce, Enum.Material.Neon, { Transparency = 0.6, CanCollide = false })
		local light = Build.Light(flame, C.Crystal, 20, 0)
		table.insert(plates, { Plate = plate, Flame = flame, Light = light, Post = post })
	end
	-- Мост к острову появляется, когда горят все фонари
	local bridge = {}
	for i = 1, 6 do
		local pos = z + Vector3.new(0, -0.4, 58 - i * 7)
		table.insert(bridge, Build.Part(lake, { Name = "Bridge" .. i, Size = Vector3.new(6, 0.8, 6.4), CFrame = CFrame.new(pos), Color = C.Ice, Material = Enum.Material.Glass, Transparency = 1, CanCollide = false }))
	end
	-- Остров отделён "полыньёй" (невидимая стена до решения загадки)
	local barrier = Build.Part(lake, { Name = "IslandBarrier", Shape = Enum.PartType.Cylinder, Size = Vector3.new(30, 46, 46), CFrame = CFrame.new(z + Vector3.new(0, 12, 0)) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 0.85, Color = C.Crystal, Material = Enum.Material.ForceField, CanCollide = true })
	world.Puzzles.Lanterns = { Plates = plates, Bridge = bridge, Barrier = barrier }
	local runeLake = Build.Part(lake, { Name = "LakeRune", Size = Vector3.new(1.6, 2.2, 0.4), CFrame = CFrame.new(z + Vector3.new(-3, 3, 0)), Color = C.DeepIce, Material = Enum.Material.Neon })
	Build.Float(runeLake, 0.3, 1)
	world.Runes.Lake = { Prompt = Build.Prompt(runeLake, "Взять руну", "Руна дракона", 0.5, 8), Part = runeLake }
	local iskrik = placeCreature(lake, "Iskrik", CFrame.new(z + Vector3.new(4, 4, 2)), 1)
	local iskrikPart = Build.Part(lake, { Size = Vector3.new(5, 5, 5), CFrame = CFrame.new(z + Vector3.new(4, 4, 2)), Transparency = 1, CanCollide = false })
	world.Creatures.Iskrik = { Model = iskrik, Prompt = Build.Prompt(iskrikPart, "Поймать искорку", "Искрик", 0.8, 9) }
	-- Реликвии подо льдом (видны с фонарём 2 уровня)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		local p = z + Vector3.new(math.cos(a) * (35 + i * 6), -0.5, math.sin(a) * (35 + i * 6))
		anomaly(world, p, "UnderIce", { Items = { LakeRelic = 1 }, Coins = 20 }, "Реликвия подо льдом")
	end
	anomaly(world, z + Vector3.new(80, 0, -40), "Common", { Items = { AnomalySample = 1 }, Coins = 15 }, "Трещина-зеркало")
	-- Туман над озером
	local mist = Build.Part(lake, { Size = Vector3.new(180, 1, 180), CFrame = CFrame.new(z + Vector3.new(0, 1, 0)), Transparency = 1, CanCollide = false, CanQuery = false })
	Build.Particles(mist, "Mist", Color3.fromRGB(220, 245, 255), 4)
end

local function buildDragonCave(world, folder, o: Vector3)
	local terrain = workspace.Terrain
	local z = o + Zones.List.DragonCave.Offset
	local cave = Build.Folder(folder, "DragonCave")
	terrain:FillBall(z + Vector3.new(0, 10, 0), 62, Enum.Material.Basalt)
	terrain:FillBall(z + Vector3.new(0, 12, 0), 44, Enum.Material.Air)
	terrain:FillBlock(CFrame.new(z + Vector3.new(0, -3, 0)), Vector3.new(90, 6, 90), Enum.Material.Glacier)
	-- Туннель от долины (северо-восток пещеры)
	local tunnelStart = z + Vector3.new(50, 0, 40)
	terrain:FillBlock(CFrame.lookAt(z + Vector3.new(32, 7, 26), z + Vector3.new(0, 7, 0)) * CFrame.new(0, 0, 0), Vector3.new(14, 14, 40), Enum.Material.Air)
	-- Дверь трёх рун и алтарь
	local door = Build.Part(cave, { Name = "RuneDoor", Size = Vector3.new(16, 16, 2), CFrame = CFrame.lookAt(z + Vector3.new(48, 8, 39), z + Vector3.new(0, 8, 0)), Color = Color3.fromRGB(40, 70, 120), Material = Enum.Material.Slate })
	local glyphs = {}
	for i = 1, 3 do
		local g = Build.Part(cave, { Size = Vector3.new(2, 2.6, 0.3), CFrame = door.CFrame * CFrame.new((i - 2) * 4, 2, 1.1), Color = C.Crystal, Material = Enum.Material.Neon, Transparency = 0.8, CanCollide = false })
		table.insert(glyphs, g)
	end
	local altar = Build.Part(cave, { Name = "RuneAltar", Size = Vector3.new(4, 3, 4), CFrame = CFrame.new(tunnelStart + Vector3.new(8, 1.5, 8)), Color = Color3.fromRGB(60, 70, 110), Material = Enum.Material.Slate })
	Build.Label(altar, "Три руны откроют путь", C.Crystal, 5, 8)
	world.Puzzles.DragonDoor = { Door = door, Glyphs = glyphs, Prompt = Build.Prompt(altar, "Вставить руны", "Алтарь дракона", 1.5, 10) }
	-- Дракон Борей спит на ледяном ложе
	local dragon = Build.Model(cave, "IceDragon")
	local dPos = z + Vector3.new(-10, 0, -10)
	local body = Build.Part(dragon, { Size = Vector3.new(16, 10, 26), CFrame = CFrame.new(dPos + Vector3.new(0, 5, 0)), Color = Color3.fromRGB(130, 200, 245), Material = Enum.Material.Glacier })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = body
	local head = Build.Part(dragon, { Size = Vector3.new(8, 7, 10), CFrame = CFrame.new(dPos + Vector3.new(0, 4, -17)), Color = Color3.fromRGB(150, 215, 250), Material = Enum.Material.Glacier })
	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Sphere
	headMesh.Parent = head
	for _, side in { -1, 1 } do
		Build.Wedge(dragon, { Size = Vector3.new(1, 8, 3), CFrame = CFrame.new(dPos + Vector3.new(side * 2.5, 9, -18)) * CFrame.Angles(0.5, 0, side * 0.3), Color = C.Crystal, Material = Enum.Material.Neon })
		Build.Wedge(dragon, { Size = Vector3.new(0.6, 12, 18), CFrame = CFrame.new(dPos + Vector3.new(side * 10, 9, 0)) * CFrame.Angles(0, 0, side * 1.1), Color = C.Crystal, Material = Enum.Material.Glass, Transparency = 0.3 })
		Build.Part(dragon, { Size = Vector3.new(2.2, 0.4, 1.2), CFrame = CFrame.new(dPos + Vector3.new(side * 2, 5.5, -21.8)), Color = Color3.fromRGB(30, 50, 90), Material = Enum.Material.SmoothPlastic }) -- закрытые глаза
	end
	for i = 1, 6 do
		Build.Part(dragon, { Size = Vector3.new(4 - i * 0.5, 3 - i * 0.35, 5), CFrame = CFrame.new(dPos + Vector3.new(math.sin(i) * 4, 2, 13 + i * 4.5)), Color = Color3.fromRGB(130, 200, 245), Material = Enum.Material.Glacier })
	end
	local breath = Build.Part(dragon, { Size = Vector3.one, CFrame = CFrame.new(dPos + Vector3.new(0, 3, -23)), Transparency = 1, CanCollide = false })
	Build.Particles(breath, "Mist", Color3.fromRGB(200, 240, 255), 2)
	Build.Light(body, C.Crystal, 40, 1.2)
	dragon:SetAttribute("Breathing", true)
	CollectionService:AddTag(dragon, "SleepingDragon")
	local dragonPrompt = Build.Prompt(head, "Тихо изучить", "Ледяной дракон Борей", 1.5, 18)
	world.Creatures.IceDragon = { Model = dragon, Prompt = dragonPrompt, Discoverable = true }
	-- Гнездо с Фростиком
	local nest = z + Vector3.new(18, 0, -22)
	Build.Pillar(cave, nest, 1.4, 10, Color3.fromRGB(180, 210, 240), Enum.Material.Glacier)
	for i = 1, 3 do
		Build.Ball(cave, nest + Vector3.new(math.cos(i * 2) * 2.5, 2.2, math.sin(i * 2) * 2.5), 2.2, C.Snow, Enum.Material.Glass, { Transparency = 0.2 })
	end
	local frostik = placeCreature(cave, "Frostik", CFrame.new(nest + Vector3.new(0, 4.5, 0)), 1)
	local fPart = Build.Part(cave, { Size = Vector3.new(6, 6, 6), CFrame = CFrame.new(nest + Vector3.new(0, 4, 0)), Transparency = 1, CanCollide = false })
	world.Creatures.Frostik = { Model = frostik, Prompt = Build.Prompt(fPart, "Подружиться", "Фростик", 2, 10), NeedsDragon = true }
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		decoCrystal(cave, z + Vector3.new(math.cos(a) * 34, 0, math.sin(a) * 34), 2, i % 2 == 0 and C.Crystal or C.Violet, true)
	end
	anomaly(world, z + Vector3.new(-25, 1, 20), "Secret", { Crystals = 6, Coins = 100 }, "Чешуйка дракона")
end

---------------------------------------------------------------------------
-- Главная функция
---------------------------------------------------------------------------
function IceWorldBuilder.Build(parent: Instance, origin: Vector3)
	local folder = Build.Folder(parent, "IceWorld")
	local world = {
		Origin = origin,
		Folder = folder,
		Nodes = {},
		Anomalies = {},
		Puzzles = {},
		Creatures = {},
		Runes = {},
	}
	local terrain = workspace.Terrain
	-- Основание мира: снежная равнина
	terrain:FillBlock(CFrame.new(origin + Vector3.new(0, -6, -150)), Vector3.new(720, 12, 640), Enum.Material.Snow)
	world.Bounds = { CFrame = CFrame.new(origin + Vector3.new(0, 30, -150)), Size = Vector3.new(740, 140, 660) }

	buildValley(world, folder, origin)
	buildCave(world, folder, origin)
	buildForest(world, folder, origin)
	buildLake(world, folder, origin)
	buildDragonCave(world, folder, origin)

	-- Полярное сияние в небе (Beam между двумя точками)
	local skyA = Build.Part(folder, { Size = Vector3.one, CFrame = CFrame.new(origin + Vector3.new(-300, 160, -350)), Transparency = 1, CanCollide = false, CanQuery = false })
	local skyB = Build.Part(folder, { Size = Vector3.one, CFrame = CFrame.new(origin + Vector3.new(300, 170, -300)), Transparency = 1, CanCollide = false, CanQuery = false })
	local a0 = Instance.new("Attachment")
	a0.Parent = skyA
	local a1 = Instance.new("Attachment")
	a1.Parent = skyB
	local aurora = Instance.new("Beam")
	aurora.Attachment0 = a0
	aurora.Attachment1 = a1
	aurora.Width0 = 60
	aurora.Width1 = 90
	aurora.CurveSize0 = 120
	aurora.CurveSize1 = -80
	aurora.FaceCamera = true
	aurora.LightEmission = 1
	aurora.Texture = "rbxasset://textures/particles/smoke_main.dds"
	aurora.TextureSpeed = 0.05
	aurora.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 255, 200)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 180, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 130, 255)) })
	aurora.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) })
	aurora.Parent = skyA

	-- Мировая точка появления (на случай смерти/перезахода на сервере экспедиции)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "WorldSpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(world.Spawn.Position - Vector3.new(0, 3.4, 0))
	spawn.Anchored = true
	spawn.Transparency = 1
	spawn.CanCollide = true
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Enabled = parent:GetAttribute("IsExpeditionServer") == true
	spawn.Parent = folder

	return world
end

-- Убирает мир (нужно в Studio, где миры создаются и удаляются на ходу)
function IceWorldBuilder.Destroy(world)
	if world.Folder then
		world.Folder:Destroy()
	end
	local b = world.Bounds
	if b then
		workspace.Terrain:FillBlock(b.CFrame, b.Size, Enum.Material.Air)
	end
end

return IceWorldBuilder
