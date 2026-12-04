--[[
	WorldService — строит лобби и ледяные миры и подключает к ним игровую логику:
	добычу ресурсов, существ, руны, открытие зон, выход из экспедиции.
	Загадки вынесены в PuzzleService, инструменты — в ToolService.

	Все проверки на сервере: участник ли игрок этой экспедиции, стоит ли рядом,
	хватает ли уровня инструмента, держал ли кнопку нужное время.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Zones = require(Shared.Config.Zones)
local Tools = require(Shared.Config.Tools)
local Pets = require(Shared.Config.Pets)
local Levels = require(Shared.Config.Levels)

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local LobbyBuilder = require(WorldFolder.LobbyBuilder)
local IceWorldBuilder = require(WorldFolder.IceWorldBuilder)

local WorldService = {}
WorldService.Lobby = nil
WorldService.PlayerZone = {} -- [player] = zoneId
local services
local worldsFolder
local prebuilt = nil -- на сервере экспедиции мир строится сразу при запуске

-- Порядок проверки зон: сначала маленькие "вложенные", долина последней
local ZONE_PRIORITY = { "DragonCave", "CrystalCave", "FrozenLake", "IceForest", "FrozenValley" }

function WorldService:Init(registry)
	services = registry
	worldsFolder = Instance.new("Folder")
	worldsFolder.Name = "Worlds"
	worldsFolder.Parent = workspace
end

function WorldService:Start()
	local isExpedition = services.ExpeditionService.IsExpeditionServer
	worldsFolder:SetAttribute("IsExpeditionServer", isExpedition)
	if isExpedition then
		prebuilt = IceWorldBuilder.Build(worldsFolder, GameConfig.Expedition.ServerWorldOrigin)
	else
		self.Lobby = LobbyBuilder.Build(workspace)
		services.LobbyService:Setup(self.Lobby)
		-- Кто успел появиться до постройки лобби — переносим на спавн
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character and not services.ExpeditionService.PlayerContext[player] then
				character:PivotTo(self.Lobby.Spawn + Vector3.new(0, 3, 0))
			end
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		self.PlayerZone[player] = nil
	end)

	-- Отслеживание зон: раз в секунду, только для игроков в экспедициях
	task.spawn(function()
		while true do
			task.wait(1)
			for _, ctx in services.ExpeditionService.Contexts do
				for player in ctx.Members do
					self:UpdateZone(ctx, player)
				end
			end
		end
	end)
end

function WorldService:LobbySpawn(): CFrame?
	return self.Lobby and self.Lobby.Spawn or nil
end

---------------------------------------------------------------------------
-- Создание мира для экспедиции
---------------------------------------------------------------------------
function WorldService:CreateWorld(ctx, origin: Vector3)
	local world
	if prebuilt then
		world = prebuilt
		prebuilt = nil
	else
		world = IceWorldBuilder.Build(worldsFolder, origin)
	end
	world.Clues = {} -- [player] = { [clueIndex] = true }
	world.Unlocked = {} -- [player] = { [ключ] = true }
	world.HoldStart = {} -- [player] = os.clock()
	self:WireNodes(ctx, world)
	self:WireCreatures(ctx, world)
	self:WireRunes(ctx, world)
	world.ExitPrompt.Triggered:Connect(function(player)
		if services.ExpeditionService:GetContext(player) == ctx then
			services.ExpeditionService:Complete(player)
		end
	end)
	services.PuzzleService:Setup(ctx, world)
	return world
end

function WorldService:DestroyWorld(ctx)
	if ctx.World then
		services.PuzzleService:Cleanup(ctx)
		IceWorldBuilder.Destroy(ctx.World)
	end
end

function WorldService:OnPlayerEntered(ctx, player: Player)
	ctx.World.Clues[player] = ctx.World.Clues[player] or {}
	ctx.World.Unlocked[player] = ctx.World.Unlocked[player] or {}
	services.PuzzleService:SendState(ctx, player)
	services.SecurityService:Fire(player, "Dialog", "Доктор Нора (по рации)", {
		"Ты внутри холодильника! Это целая ледяная планета.",
		"Собирай ресурсы, пользуйся сканером и ищи следы существ.",
		"Тотемы в долине откроют Кристальную пещеру. Крими где-то там!",
	})
end

function WorldService:OnPlayerLeft(ctx, player: Player)
	local world = ctx.World
	if world then
		world.Clues[player] = nil
		world.Unlocked[player] = nil
		world.HoldStart[player] = nil
	end
	self.PlayerZone[player] = nil
	services.ToolService:ForgetPlayer(player)
end

local function inContext(ctx, player: Player): boolean
	return services.ExpeditionService:GetContext(player) == ctx
end

---------------------------------------------------------------------------
-- Ресурсы
---------------------------------------------------------------------------
local function setNodeVisible(node, visible: boolean)
	for _, d in node.Model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "PromptPart" then
			if visible then
				d.Transparency = d:GetAttribute("BaseTransparency") or d.Transparency
			else
				if d:GetAttribute("BaseTransparency") == nil then
					d:SetAttribute("BaseTransparency", d.Transparency)
				end
				d.Transparency = 1
			end
		elseif d:IsA("PointLight") or d:IsA("ParticleEmitter") then
			d.Enabled = visible
		elseif d:IsA("Decal") or d:IsA("Texture") then
			d.Transparency = visible and 0 or 1
		end
	end
	node.Prompt.Enabled = visible
end

function WorldService:WireNodes(ctx, world)
	for _, node in world.Nodes do
		node.Prompt.PromptButtonHoldBegan:Connect(function(player)
			world.HoldStart[player] = os.clock()
		end)
		node.Prompt.Triggered:Connect(function(player)
			self:Harvest(ctx, world, player, node)
		end)
	end
end

function WorldService:Harvest(ctx, world, player: Player, node)
	if not inContext(ctx, player) or not node.Available then
		return
	end
	local d = services.PlayerDataService:Get(player)
	if not d then
		return
	end
	if not services.SecurityService:IsNear(player, node.Position, 14) then
		return
	end
	local level = d.Tools.Extractor
	local tool = Tools.GetLevelData("Extractor", level)
	if node.Hardness > tool.Hardness then
		services.SecurityService:Notify(player, "Слишком прочно! Улучши экстрактор в мастерской Бюро.", "Error", "⛏️")
		return
	end
	-- Защита от мгновенной добычи: кнопку нужно удерживать
	local started = world.HoldStart[player]
	world.HoldStart[player] = nil
	if not started or os.clock() - started < tool.HoldSeconds * 0.7 then
		return
	end
	node.Available = false
	setNodeVisible(node, false)
	task.delay(node.Respawn, function()
		if node.Model.Parent then
			node.Available = true
			setNodeVisible(node, true)
		end
	end)
	local yield = tool.Yield
	services.InventoryService:Add(player, node.ItemId, yield)
	local coins = math.floor(2 * yield * services.EconomyService:CoinMultiplier(player))
	services.EconomyService:Add(player, "Coins", coins)
	services.ProgressionService:Reward(player, "ResourceCollected", yield)
	local progress = ctx.Progress[player]
	if progress then
		progress.Resources += yield
	end
	services.PetService:Emote(player, "Happy")
	services.SecurityService:Fire(player, "Effect", "Collect", { Position = node.Position, ItemId = node.ItemId, Count = yield, Coins = coins })
end

---------------------------------------------------------------------------
-- Существа
---------------------------------------------------------------------------
local function hideWild(creatureInfo, player: Player)
	-- Модель существа в мире остаётся для остальных; игроку показываем эффект
	services.SecurityService:Fire(player, "Effect", "CreatureJoined", { PetId = creatureInfo.Model:GetAttribute("WildPet") })
end

function WorldService:TryGetCreature(ctx, world, player: Player, petId: string)
	if not inContext(ctx, player) then
		return
	end
	local info = world.Creatures[petId]
	local d = services.PlayerDataService:Get(player)
	if not info or not d then
		return
	end
	local def = Pets.Get(petId)
	if d.Pets[petId] then
		services.SecurityService:Notify(player, def.Name .. " уже с тобой! Он рад встрече.", "Pet", "💙")
		services.PetService:Emote(player, "Happy")
		return
	end
	if info.NeedsClues then
		local clues = world.Clues[player] or {}
		local found = 0
		for _ in clues do
			found += 1
		end
		if found < #info.Clues then
			services.SecurityService:Notify(player, "Здесь кто-то прячется… Найди все следы (" .. found .. "/" .. #info.Clues .. ")", "Info", "👣")
			return
		end
	end
	if info.NeedsAnomaly and not (world.Unlocked[player] or {})[info.NeedsAnomaly] then
		services.SecurityService:Notify(player, "Кристалл молчит. Попробуй найти его гул сканером.", "Info", "📡")
		return
	end
	if info.NeedsDragon and not d.Discovered.Creatures.IceDragon then
		services.SecurityService:Notify(player, "Детёныш прячется. Сначала тихо изучи спящего дракона.", "Info", "🐉")
		return
	end
	if petId == "Kreemi" then
		services.ProgressionService:Reward(player, "CreatureRescued")
		services.SecurityService:Fire(player, "Effect", "KreemiRescued", {})
		services.SecurityService:Fire(player, "Dialog", "Крими", { "Кри-ми! ✨", "(Крими радостно кружится вокруг тебя — теперь вы друзья!)" })
	end
	hideWild(info, player)
	services.PetService:GrantPet(player, petId)
	local progress = ctx.Progress[player]
	if progress then
		progress.Puzzles += 1 -- найденное существо тоже считается достижением экспедиции
	end
end

function WorldService:WireCreatures(ctx, world)
	for petId, info in world.Creatures do
		if info.Discoverable then
			info.Prompt.Triggered:Connect(function(player)
				if not inContext(ctx, player) then
					return
				end
				local d = services.PlayerDataService:Get(player)
				if not d then
					return
				end
				if not d.Discovered.Creatures.IceDragon then
					d.Discovered.Creatures.IceDragon = true
					services.PlayerDataService:Changed(player, "Discovered")
					services.ProgressionService:Reward(player, "CreatureFound")
					services.QuestService:Record(player, "CreatureFound:IceDragon", 1)
					services.SecurityService:Notify(player, "Открыто существо: " .. Pets.Discoverables.IceDragon.Name .. "!", "Pet", "🐉")
				end
				services.SecurityService:Fire(player, "Effect", "DragonStir", { Position = info.Model:GetPivot().Position })
			end)
		else
			info.Prompt.Triggered:Connect(function(player)
				self:TryGetCreature(ctx, world, player, petId)
			end)
		end
		if info.Clues then
			for index, clue in info.Clues do
				clue.Triggered:Connect(function(player)
					if not inContext(ctx, player) then
						return
					end
					world.Clues[player] = world.Clues[player] or {}
					if not world.Clues[player][index] then
						world.Clues[player][index] = true
						local found = 0
						for _ in world.Clues[player] do
							found += 1
						end
						services.SecurityService:Notify(player, "Следы маленьких лапок (" .. found .. "/" .. #info.Clues .. ")", "Info", "👣")
						services.PetService:Emote(player, "Surprised")
						if found == #info.Clues then
							services.SecurityService:Fire(player, "CompassResult", { Position = info.Model:GetPivot().Position, Label = "Следы ведут сюда!" })
						end
					end
				end)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Руны дракона (по одной на игрока навсегда)
---------------------------------------------------------------------------
function WorldService:WireRunes(ctx, world)
	for key, rune in world.Runes do
		rune.Prompt.Triggered:Connect(function(player)
			if not inContext(ctx, player) then
				return
			end
			local d = services.PlayerDataService:Get(player)
			if not d then
				return
			end
			if rune.Prompt:GetAttribute("NeedsLantern") and not player:GetAttribute("LanternOn") then
				services.SecurityService:Notify(player, "Слишком темно! Включи фонарь.", "Info", "🔦")
				services.PetService:Emote(player, "Scared")
				return
			end
			local secretKey = "Rune_" .. key
			if d.Secrets[secretKey] then
				services.SecurityService:Notify(player, "Эта руна уже у тебя.", "Info", "🔷")
				return
			end
			d.Secrets[secretKey] = true
			services.PlayerDataService:Changed(player, "Secrets")
			services.InventoryService:Add(player, "DragonRune", 1)
			services.ProgressionService:Reward(player, "SecretFound")
			services.SecurityService:Notify(player, "Руна дракона найдена! (" .. services.InventoryService:Count(player, "DragonRune") .. "/3)", "Reward", "🔷")
			services.SecurityService:Fire(player, "Effect", "Collect", { Position = rune.Part.Position, ItemId = "DragonRune", Count = 1, Coins = 0 })
		end)
	end
end

---------------------------------------------------------------------------
-- Зоны
---------------------------------------------------------------------------
function WorldService:ZoneAt(ctx, position: Vector3): string?
	local origin = ctx.World.Origin
	for _, zoneId in ZONE_PRIORITY do
		local zone = Zones.List[zoneId]
		local center = origin + zone.Offset
		local flat = Vector3.new(position.X - center.X, 0, position.Z - center.Z)
		if flat.Magnitude <= zone.Radius then
			return zoneId
		end
	end
	return nil
end

function WorldService:UpdateZone(ctx, player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not ctx.World then
		return
	end
	local zoneId = self:ZoneAt(ctx, root.Position)
	if not zoneId or self.PlayerZone[player] == zoneId then
		return
	end
	self.PlayerZone[player] = zoneId
	player:SetAttribute("Zone", zoneId)
	local d = services.PlayerDataService:Get(player)
	local isNew = d ~= nil and not d.Discovered.Zones[zoneId]
	services.SecurityService:Fire(player, "Zone", zoneId, isNew)
	if isNew then
		d.Discovered.Zones[zoneId] = true
		services.PlayerDataService:Changed(player, "Discovered")
		services.ProgressionService:Reward(player, "ZoneDiscovered")
		services.QuestService:Record(player, "ZoneDiscovered:" .. zoneId, 1)
		services.SecurityService:Notify(player, "Новая зона: " .. Zones.List[zoneId].LocalName .. "  +" .. Levels.XpRewards.ZoneDiscovered .. " XP", "Zone", "🗺️")
	end
end

return WorldService
