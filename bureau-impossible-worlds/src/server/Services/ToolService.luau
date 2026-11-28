--[[
	ToolService — инструменты исследователя и их улучшения.

	  Scanner   (Q / кнопка)  — импульс: показывает аномалии в радиусе.
	                            Ур.2 видит редкие, ур.3 — секреты. Радиус + Sense питомца.
	  Lantern   (F / кнопка)  — свет. С ур.2 показывает реликвии подо льдом.
	  Extractor (удержание)   — скорость, количество и прочность добычи (см. WorldService).
	  Compass   (R / кнопка)  — направление к ближайшему существу или секрету.

	Клиент только просит "использовать". Что найдено — решает сервер.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tools = require(Shared.Config.Tools)
local GameConfig = require(Shared.Config.GameConfig)

local ToolService = {}
ToolService.Revealed = {} -- [player] = { [anomalyId] = anomaly }
ToolService.Sampled = {} -- [player] = { [anomalyId] = true }
ToolService.Cooldowns = {} -- [player] = { [toolId] = os.clock() }
local services

function ToolService:Init(registry)
	services = registry
end

function ToolService:Start()
	services.SecurityService:OnEvent("UseTool", { Args = { "string", "string?" }, Rate = 5 }, function(player, toolId, arg)
		if toolId == "Scanner" then
			self:Scan(player)
		elseif toolId == "Lantern" then
			self:SetLantern(player, arg == "1")
		elseif toolId == "Compass" then
			self:Compass(player)
		elseif toolId == "Sample" and arg then
			self:Sample(player, arg)
		end
	end)
	services.SecurityService:OnEvent("UpgradeTool", { Args = { "string" }, Rate = 2 }, function(player, toolId)
		self:Upgrade(player, toolId)
	end)
	Players.PlayerRemoving:Connect(function(player)
		self:ForgetPlayer(player)
		self.Cooldowns[player] = nil
	end)

	-- Фонарь подсвечивает реликвии подо льдом
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, ctx in services.ExpeditionService.Contexts do
				for player in ctx.Members do
					if player:GetAttribute("LanternOn") then
						self:LanternReveal(ctx, player)
					end
				end
			end
		end
	end)
end

function ToolService:ForgetPlayer(player: Player)
	self.Revealed[player] = nil
	self.Sampled[player] = nil
	player:SetAttribute("LanternOn", nil)
end

local function onCooldown(self, player: Player, toolId: string): boolean
	local list = self.Cooldowns[player] or {}
	self.Cooldowns[player] = list
	local t = os.clock()
	local cd = GameConfig.ToolCooldowns[toolId] or 1
	if list[toolId] and t - list[toolId] < cd then
		return true
	end
	list[toolId] = t
	return false
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") or nil
end

local function payload(a)
	return { Id = a.Id, Position = a.Position, Kind = a.Kind, Label = a.Label }
end

function ToolService:Scan(player: Player)
	local ctx = services.ExpeditionService:GetContext(player)
	local d = services.PlayerDataService:Get(player)
	local root = rootOf(player)
	if not ctx or not d or not root then
		services.SecurityService:Notify(player, "Сканер работает в экспедиции.", "Info", "📡")
		return
	end
	if onCooldown(self, player, "Scanner") then
		return
	end
	local data = Tools.GetLevelData("Scanner", d.Tools.Scanner)
	local radius = data.Radius + services.PetService:ActiveStat(player, "Sense")
	local revealed = self.Revealed[player] or {}
	self.Revealed[player] = revealed
	local sampled = self.Sampled[player] or {}
	local found = {}
	local hidden = 0
	for _, a in ctx.World.Anomalies do
		if not sampled[a.Id] and a.Kind ~= "UnderIce" and (a.Position - root.Position).Magnitude <= radius then
			local visible = a.Kind == "Common" or (a.Kind == "Rare" and data.ShowsRare) or (a.Kind == "Secret" and data.ShowsSecrets)
			if visible then
				revealed[a.Id] = a
				table.insert(found, payload(a))
			else
				hidden += 1
			end
		end
	end
	services.SecurityService:Fire(player, "Effect", "ScanPulse", { Radius = radius })
	services.SecurityService:Fire(player, "ScanResult", found)
	if #found > 0 then
		services.PetService:Emote(player, "Surprised")
	end
	if hidden > 0 then
		services.SecurityService:Notify(player, "Сканер чувствует что-то ещё (" .. hidden .. "), но нужен уровень повыше.", "Info", "📡")
	elseif #found == 0 then
		services.SecurityService:Notify(player, "Рядом аномалий нет. Попробуй в другом месте.", "Info", "📡")
	end
end

function ToolService:LanternReveal(ctx, player: Player)
	local d = services.PlayerDataService:Get(player)
	local root = rootOf(player)
	if not d or not root then
		return
	end
	local data = Tools.GetLevelData("Lantern", d.Tools.Lantern)
	if not data.RevealsUnderIce then
		return
	end
	local range = data.Range + services.PetService:ActiveStat(player, "Glow")
	local revealed = self.Revealed[player] or {}
	self.Revealed[player] = revealed
	local sampled = self.Sampled[player] or {}
	local newly = {}
	for _, a in ctx.World.Anomalies do
		if a.Kind == "UnderIce" and not revealed[a.Id] and not sampled[a.Id] and (a.Position - root.Position).Magnitude <= range then
			revealed[a.Id] = a
			table.insert(newly, payload(a))
		end
	end
	if #newly > 0 then
		services.SecurityService:Fire(player, "ScanResult", newly, true)
		services.SecurityService:Notify(player, "Фонарь осветил что-то подо льдом!", "Info", "🔦")
	end
end

function ToolService:SetLantern(player: Player, on: boolean)
	if onCooldown(self, player, "Lantern") then
		return
	end
	player:SetAttribute("LanternOn", on or nil)
	local d = services.PlayerDataService:Get(player)
	if d then
		local data = Tools.GetLevelData("Lantern", d.Tools.Lantern)
		player:SetAttribute("LanternRange", data.Range + services.PetService:ActiveStat(player, "Glow"))
		player:SetAttribute("LanternBrightness", data.Brightness)
	end
end

function ToolService:Sample(player: Player, anomalyId: string)
	local ctx = services.ExpeditionService:GetContext(player)
	local d = services.PlayerDataService:Get(player)
	local revealed = self.Revealed[player]
	local a = revealed and revealed[anomalyId]
	if not ctx or not d or not a then
		return
	end
	if not services.SecurityService:IsNear(player, a.Position, 12) then
		services.SecurityService:Notify(player, "Подойди ближе к аномалии.", "Info", "📡")
		return
	end
	local sampled = self.Sampled[player] or {}
	self.Sampled[player] = sampled
	if sampled[anomalyId] then
		return
	end
	sampled[anomalyId] = true
	revealed[anomalyId] = nil
	-- Секреты дают награду один раз навсегда
	if a.Kind == "Secret" then
		local key = "Anomaly_" .. (a.Label or a.Id)
		if d.Secrets[key] then
			services.SecurityService:Notify(player, "Этот секрет ты уже открывал.", "Info", "🔍")
			services.SecurityService:Fire(player, "Effect", "Sampled", { Id = anomalyId })
			return
		end
		d.Secrets[key] = true
		services.PlayerDataService:Changed(player, "Secrets")
		services.ProgressionService:Reward(player, "SecretFound")
	else
		services.ProgressionService:Reward(player, "AnomalyScanned")
	end
	services.EconomyService:Grant(player, a.Reward, a.Label or "Аномалия")
	if a.Kind ~= "UnderIce" then
		services.QuestService:Record(player, "Scan", 1)
	end
	if a.Unlocks then
		ctx.World.Unlocked[player] = ctx.World.Unlocked[player] or {}
		ctx.World.Unlocked[player][a.Unlocks] = true
		services.SecurityService:Notify(player, "Кристалл рядом отозвался… Кто-то хочет познакомиться!", "Pet", "💎")
	end
	local progress = ctx.Progress[player]
	if progress then
		progress.Resources += 1
	end
	services.PetService:Emote(player, "Happy")
	services.SecurityService:Fire(player, "Effect", "Sampled", { Id = anomalyId, Position = a.Position })
end

function ToolService:Compass(player: Player)
	local ctx = services.ExpeditionService:GetContext(player)
	local d = services.PlayerDataService:Get(player)
	local root = rootOf(player)
	if not ctx or not d or not root then
		services.SecurityService:Notify(player, "Компас работает в экспедиции.", "Info", "🧭")
		return
	end
	if onCooldown(self, player, "Compass") then
		return
	end
	local data = Tools.GetLevelData("Compass", d.Tools.Compass)
	local best, bestDist, bestLabel = nil, data.Range, nil
	local function consider(position: Vector3, label: string)
		local dist = (position - root.Position).Magnitude
		if dist < bestDist then
			best, bestDist, bestLabel = position, dist, label
		end
	end
	for petId, info in ctx.World.Creatures do
		if info.Discoverable then
			if not d.Discovered.Creatures.IceDragon and data.FindsDragonCave then
				consider(info.Model:GetPivot().Position, "Что-то огромное спит…")
			end
		elseif not d.Pets[petId] then
			consider(info.Model:GetPivot().Position, "Неизвестное существо")
		end
	end
	if data.FindsSecrets then
		local sampled = self.Sampled[player] or {}
		for _, a in ctx.World.Anomalies do
			if a.Kind == "Secret" and not sampled[a.Id] and not d.Secrets["Anomaly_" .. (a.Label or a.Id)] then
				consider(a.Position, "Секрет")
			end
		end
	end
	if data.FindsDragonCave and ctx.PuzzleState and not ctx.PuzzleState.Dragon.Solved then
		consider(ctx.World.Puzzles.DragonDoor.Door.Position, "Дверь трёх рун")
	end
	if best then
		services.SecurityService:Fire(player, "CompassResult", { Position = best, Label = bestLabel, Distance = math.floor(bestDist) })
	else
		services.SecurityService:Fire(player, "CompassResult", nil)
		services.SecurityService:Notify(player, "Стрелка крутится — поблизости ничего нового. Улучши компас!", "Info", "🧭")
	end
end

function ToolService:Upgrade(player: Player, toolId: string)
	local d = services.PlayerDataService:Get(player)
	local def = Tools.List[toolId]
	if not d or not def then
		return
	end
	local current = d.Tools[toolId] or 1
	local nextData = def.Levels[current + 1]
	if not nextData then
		services.SecurityService:Notify(player, def.Name .. " уже максимального уровня!", "Info", "⭐")
		return
	end
	if d.Level < (nextData.RequiredLevel or 1) then
		services.SecurityService:Notify(player, "Нужен уровень игрока " .. nextData.RequiredLevel, "Error", "🔒")
		return
	end
	if not services.EconomyService:Spend(player, nextData.Cost) then
		services.SecurityService:Notify(player, "Не хватает валюты для улучшения.", "Error", "🪙")
		return
	end
	d.Tools[toolId] = current + 1
	services.PlayerDataService:Changed(player, "Tools")
	services.SecurityService:Notify(player, def.Name .. ": уровень " .. (current + 1) .. "!", "Reward", "🔧")
	services.SecurityService:Fire(player, "Effect", "Upgrade", { Tool = toolId })
	if toolId == "Lantern" and player:GetAttribute("LanternOn") then
		self:SetLantern(player, true)
	end
end

return ToolService
