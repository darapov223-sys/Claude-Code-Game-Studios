--[[
	ExpeditionService — команды до 4 игроков и настоящие совместные экспедиции.

	Как это работает:
	  ЛОББИ (обычный сервер):
	    * Игрок у терминала создаёт команду (открытую или по приглашениям).
	    * Другие вступают, нажимают "Готов". Лидер нажимает "Начать".
	    * Сервер делает обратный отсчёт и отправляет ВСЮ команду одним
	      TeleportService:TeleportAsync в ОДИН зарезервированный сервер
	      (TeleportOptions.ReservedServerId = новый GUID экспедиции).
	    * Состав команды сервер заранее пишет в MemoryStore — сервер
	      экспедиции сверяет каждого прибывшего с этим списком. Клиент
	      ничего не решает: подделать участие нельзя.
	    * Ошибка телепорта: повторные попытки, затем понятное сообщение;
	      команда возвращается в режим сбора и не ломается.
	  СЕРВЕР ЭКСПЕДИЦИИ (зарезервированный сервер того же места):
	    * Строит ледяной мир, пускает только участников из MemoryStore.
	    * Сообщает в MemoryStore, что экспедиция жива — вылетевший игрок
	      может вернуться кнопкой "Вернуться в экспедицию" из лобби.
	    * Выход через портал: награда (один раз) и телепорт в лобби.
	  STUDIO (телепорт в Studio не работает):
	    * Та же логика, но мир строится в этом же сервере в стороне от лобби,
	      а игроки перемещаются туда. Так можно тестировать в режиме
	      "Server & Clients" с 1–4 игроками.
]]

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Levels = require(Shared.Config.Levels)
local TeamLogic = require(Shared.Logic.TeamLogic)

local CFG = GameConfig.Expedition

local ExpeditionService = {}
ExpeditionService.Teams = {} -- [teamId] = team
ExpeditionService.PlayerTeam = {} -- [userId] = teamId
ExpeditionService.Contexts = {} -- [expeditionId] = контекст экспедиции
ExpeditionService.PlayerContext = {} -- [player] = контекст
ExpeditionService.TeleportAttempts = {} -- [player] = число повторов
ExpeditionService.IsExpeditionServer = false
ExpeditionService.LocalMode = false -- Studio: мир в этом же сервере

local services
local hashMap

local function now()
	return os.time()
end

function ExpeditionService:Init(registry)
	services = registry
	self.IsExpeditionServer = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
	self.LocalMode = RunService:IsStudio() or game.PlaceId == 0
	local ok, map = pcall(function()
		return MemoryStoreService:GetHashMap(CFG.MemoryStoreName)
	end)
	if ok then
		hashMap = map
	end
end

function ExpeditionService:Start()
	services.SecurityService:OnEvent("Expedition", { Args = { "string", "string?" }, Rate = 4 }, function(player, action, arg)
		self:HandleAction(player, action, arg)
	end)
	services.SecurityService:OnEvent("ReturnToLobby", { Args = {}, Rate = 1 }, function(player)
		local ctx = self.PlayerContext[player]
		if ctx then
			self:ReturnPlayer(player, ctx, false)
		end
	end)
	services.SecurityService:OnQuery("Teams", function()
		return self:OpenTeamsList()
	end)

	Players.PlayerRemoving:Connect(function(player)
		self:LeaveTeam(player, true)
		local ctx = self.PlayerContext[player]
		if ctx then
			self:RemoveFromContext(player, ctx)
		end
		self.TeleportAttempts[player] = nil
	end)

	TeleportService.TeleportInitFailed:Connect(function(player, result, message, placeId, options)
		self:OnTeleportFailed(player, result, message, options)
	end)

	if self.IsExpeditionServer then
		self:StartExpeditionServer()
	else
		services.PlayerDataService:OnLoaded(function(player, data)
			self:CheckRejoin(player, data)
		end)
	end
end

---------------------------------------------------------------------------
-- Команды (лобби)
---------------------------------------------------------------------------

function ExpeditionService:TeamOf(player: Player)
	local id = self.PlayerTeam[player.UserId]
	return id and self.Teams[id] or nil
end

function ExpeditionService:Payload(team)
	local members = {}
	for _, userId in team.Members do
		local p = Players:GetPlayerByUserId(userId)
		table.insert(members, {
			UserId = userId,
			Name = p and p.Name or "?",
			DisplayName = p and p.DisplayName or "?",
			Level = p and (p:GetAttribute("Level") or 1) or 1,
			Ready = team.Ready[userId] == true,
			IsLeader = team.Leader == userId,
		})
	end
	return {
		Id = team.Id,
		Leader = team.Leader,
		Open = team.Open,
		State = team.State,
		Max = CFG.MaxTeamSize,
		Members = members,
	}
end

function ExpeditionService:Broadcast(team)
	local payload = self:Payload(team)
	for _, userId in team.Members do
		local p = Players:GetPlayerByUserId(userId)
		if p then
			services.SecurityService:Fire(p, "Team", payload)
		end
	end
end

function ExpeditionService:OpenTeamsList()
	local list = {}
	for _, team in self.Teams do
		if team.Open and team.State == "Forming" and #team.Members < CFG.MaxTeamSize then
			local leader = Players:GetPlayerByUserId(team.Leader)
			table.insert(list, {
				Id = team.Id,
				LeaderName = leader and leader.DisplayName or "?",
				Count = #team.Members,
				Max = CFG.MaxTeamSize,
			})
		end
	end
	return list
end

function ExpeditionService:HandleAction(player: Player, action: string, arg: string?)
	if self.IsExpeditionServer and action ~= "Rejoin" then
		return
	end
	local security = services.SecurityService
	local team = self:TeamOf(player)

	if action == "Create" then
		if self.PlayerContext[player] then
			return
		end
		if team then
			security:Notify(player, "Ты уже в команде.", "Error")
			return
		end
		local id = HttpService:GenerateGUID(false)
		local newTeam = TeamLogic.New(id, player.UserId, arg ~= "closed")
		self.Teams[id] = newTeam
		self.PlayerTeam[player.UserId] = id
		self:Broadcast(newTeam)
	elseif action == "Join" and arg then
		if team then
			security:Notify(player, "Сначала покинь текущую команду.", "Error")
			return
		end
		local target = self.Teams[arg]
		if not target then
			security:Notify(player, "Команда не найдена.", "Error")
			return
		end
		local ok, reason = TeamLogic.Join(target, player.UserId, CFG.MaxTeamSize, now())
		if not ok then
			security:Notify(player, reason or "Не получилось вступить", "Error")
			return
		end
		self.PlayerTeam[player.UserId] = target.Id
		self:Broadcast(target)
	elseif action == "Leave" then
		self:LeaveTeam(player, false)
	elseif action == "Ready" and team then
		TeamLogic.SetReady(team, player.UserId, arg == "1")
		self:Broadcast(team)
	elseif action == "SetOpen" and team then
		if team.Leader == player.UserId then
			team.Open = arg == "1"
			self:Broadcast(team)
		end
	elseif action == "Invite" and team and arg then
		local targetId = tonumber(arg)
		local target = targetId and Players:GetPlayerByUserId(targetId)
		if not target or target == player then
			return
		end
		local ok, reason = TeamLogic.Invite(team, player.UserId, target.UserId, CFG.InviteLifetime, now())
		if not ok then
			security:Notify(player, reason or "Не получилось пригласить", "Error")
			return
		end
		security:Fire(target, "Team", { Invite = true, TeamId = team.Id, From = player.DisplayName, FromUserId = player.UserId })
		security:Notify(player, "Приглашение отправлено: " .. target.DisplayName, "Info", "✉️")
	elseif action == "Kick" and team and arg then
		local targetId = tonumber(arg)
		if targetId then
			local ok, reason = TeamLogic.Kick(team, player.UserId, targetId)
			if ok then
				self.PlayerTeam[targetId] = nil
				local kicked = Players:GetPlayerByUserId(targetId)
				if kicked then
					security:Fire(kicked, "Team", nil)
					security:Notify(kicked, "Лидер исключил тебя из команды.", "Info")
				end
				self:Broadcast(team)
			else
				security:Notify(player, reason or "Ошибка", "Error")
			end
		end
	elseif action == "Start" and team then
		self:TryStart(player, team)
	elseif action == "Solo" then
		-- Быстрый старт в одиночку: команда из одного игрока
		if not team then
			local id = HttpService:GenerateGUID(false)
			team = TeamLogic.New(id, player.UserId, false)
			self.Teams[id] = team
			self.PlayerTeam[player.UserId] = id
		end
		self:TryStart(player, team)
	elseif action == "Rejoin" then
		self:Rejoin(player)
	end
end

function ExpeditionService:LeaveTeam(player: Player, disconnected: boolean)
	local team = self:TeamOf(player)
	if not team then
		return
	end
	self.PlayerTeam[player.UserId] = nil
	local result = TeamLogic.Leave(team, player.UserId)
	if not disconnected then
		services.SecurityService:Fire(player, "Team", nil)
	end
	if result == "disbanded" then
		self.Teams[team.Id] = nil
	else
		self:Broadcast(team)
	end
end

function ExpeditionService:TryStart(player: Player, team)
	local ok, reason = TeamLogic.CanStart(team, player.UserId)
	if not ok then
		services.SecurityService:Notify(player, reason or "Нельзя начать", "Error")
		return
	end
	team.State = "Launching"
	self:Broadcast(team)
	for i = CFG.CountdownSeconds, 1, -1 do
		for _, userId in team.Members do
			local p = Players:GetPlayerByUserId(userId)
			if p then
				services.SecurityService:Fire(p, "Effect", "Countdown", { Value = i })
			end
		end
		task.wait(1)
		if self.Teams[team.Id] ~= team or team.State ~= "Launching" then
			return -- кто-то вышел во время отсчёта: команда вернулась к сбору
		end
	end

	local members = {}
	for _, userId in team.Members do
		local p = Players:GetPlayerByUserId(userId)
		if p then
			table.insert(members, p)
		end
	end
	if #members == 0 then
		return
	end
	local expeditionId = HttpService:GenerateGUID(false)
	local launched
	if self.LocalMode then
		launched = self:LaunchLocal(expeditionId, members)
	else
		launched = self:LaunchReserved(expeditionId, team, members)
	end
	if launched then
		-- Команда отправилась — убираем её из лобби
		for _, userId in team.Members do
			self.PlayerTeam[userId] = nil
		end
		self.Teams[team.Id] = nil
		for _, p in members do
			services.SecurityService:Fire(p, "Team", nil)
		end
	else
		team.State = "Forming"
		self:Broadcast(team)
	end
end

---------------------------------------------------------------------------
-- Запуск на отдельном сервере (опубликованная игра)
---------------------------------------------------------------------------

local function writeRecord(expeditionId: string, record): boolean
	if not hashMap then
		return false
	end
	for attempt = 1, 3 do
		local ok = pcall(function()
			hashMap:SetAsync(expeditionId, record, CFG.MemoryStoreTTL)
		end)
		if ok then
			return true
		end
		task.wait(attempt)
	end
	return false
end

local function readRecord(expeditionId: string)
	if not hashMap then
		return nil
	end
	for attempt = 1, 3 do
		local ok, value = pcall(function()
			return hashMap:GetAsync(expeditionId)
		end)
		if ok then
			return value
		end
		task.wait(attempt)
	end
	return nil
end

function ExpeditionService:MakeOptions(expeditionId: string)
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = expeditionId
	options:SetTeleportData({ ExpeditionId = expeditionId })
	return options
end

function ExpeditionService:LaunchReserved(expeditionId: string, team, members: { Player }): boolean
	local userIds = {}
	for _, p in members do
		table.insert(userIds, p.UserId)
	end
	local record = { Members = userIds, Leader = team.Leader, World = "Fridge", Created = now(), Alive = now() }
	if not writeRecord(expeditionId, record) then
		for _, p in members do
			services.SecurityService:Notify(p, "Бюро не может открыть портал (сервис временно недоступен). Попробуй ещё раз.", "Error", "⚠️")
		end
		return false
	end
	-- Запоминаем экспедицию в профиле: так можно вернуться после вылета
	for _, p in members do
		local d = services.PlayerDataService:Get(p)
		if d then
			d.Expedition = { Id = expeditionId, Rewarded = false }
			services.PlayerDataService:Changed(p, "Expedition")
		end
		services.SecurityService:Fire(p, "Effect", "PortalEnter", {})
		self.TeleportAttempts[p] = 0
	end
	local options = self:MakeOptions(expeditionId)
	local lastErr
	for attempt = 1, CFG.TeleportRetries do
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, members, options)
		end)
		if ok then
			return true
		end
		lastErr = err
		warn("[Expedition] Телепорт, попытка " .. attempt .. ": " .. tostring(err))
		task.wait(CFG.TeleportRetryDelay)
	end
	for _, p in members do
		services.SecurityService:Notify(p, "Портал не открылся. Команда сохранена — попробуйте ещё раз.", "Error", "⚠️")
		services.SecurityService:Fire(p, "Effect", "PortalFailed", {})
	end
	warn("[Expedition] Телепорт не удался: " .. tostring(lastErr))
	return false
end

-- Если у отдельного игрока телепорт сорвался — повторяем в ТОТ ЖЕ сервер
function ExpeditionService:OnTeleportFailed(player: Player, result, message: string, options)
	local attempts = (self.TeleportAttempts[player] or 0) + 1
	self.TeleportAttempts[player] = attempts
	warn("[Expedition] TeleportInitFailed " .. player.Name .. ": " .. tostring(result) .. " " .. tostring(message))
	if attempts <= CFG.TeleportRetries and result ~= Enum.TeleportResult.Unauthorized then
		task.wait(CFG.TeleportRetryDelay)
		if player.Parent then
			pcall(function()
				TeleportService:TeleportAsync(game.PlaceId, { player }, options)
			end)
		end
	else
		services.SecurityService:Notify(player, "Не удалось попасть на сервер. Нажми «Вернуться в экспедицию» у терминала.", "Error", "⚠️")
		services.SecurityService:Fire(player, "Effect", "PortalFailed", {})
		local d = services.PlayerDataService:Get(player)
		if d then
			self:CheckRejoin(player, d)
		end
	end
end

-- Лобби: может ли игрок вернуться в незавершённую экспедицию
function ExpeditionService:CheckRejoin(player: Player, data)
	if self.LocalMode or data.Expedition.Id == "" or data.Expedition.Rewarded then
		return
	end
	task.spawn(function()
		local record = readRecord(data.Expedition.Id)
		local alive = record and (now() - (record.Alive or 0)) < 90
		local member = record and table.find(record.Members, player.UserId) ~= nil
		if alive and member and player.Parent then
			services.SecurityService:Fire(player, "Expedition", { Rejoinable = true })
		end
	end)
end

function ExpeditionService:Rejoin(player: Player)
	local d = services.PlayerDataService:Get(player)
	if not d or self.LocalMode or d.Expedition.Id == "" or d.Expedition.Rewarded then
		return
	end
	local record = readRecord(d.Expedition.Id)
	if not record or not table.find(record.Members, player.UserId) then
		services.SecurityService:Notify(player, "Эта экспедиция уже закончилась.", "Info")
		return
	end
	self.TeleportAttempts[player] = 0
	services.SecurityService:Fire(player, "Effect", "PortalEnter", {})
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, self:MakeOptions(d.Expedition.Id))
	end)
	if not ok then
		services.SecurityService:Notify(player, "Портал не открылся: попробуй ещё раз.", "Error")
		warn("[Expedition] Rejoin: " .. tostring(err))
	end
end

---------------------------------------------------------------------------
-- Сервер экспедиции
---------------------------------------------------------------------------

function ExpeditionService:StartExpeditionServer()
	local boundId = nil
	local record = nil
	local ctx = nil
	local binding = false

	local function bounce(player: Player, text: string)
		services.SecurityService:Notify(player, text, "Error")
		task.wait(2)
		pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, { player })
		end)
	end

	local function onLoaded(player: Player, data)
		local joinData = player:GetJoinData()
		local teleportData = joinData and joinData.TeleportData
		local id = type(teleportData) == "table" and teleportData.ExpeditionId or nil
		if type(id) ~= "string" or #id > 64 then
			bounce(player, "Экспедиция не найдена. Возвращаем в Бюро.")
			return
		end
		while binding do
			task.wait(0.2)
		end
		if not boundId then
			binding = true
			record = readRecord(id)
			if record then
				boundId = id
				ctx = self:CreateContext(id, record.Members, CFG.ServerWorldOrigin)
				-- Сообщаем, что экспедиция жива (для кнопки "Вернуться")
				task.spawn(function()
					while true do
						task.wait(30)
						record.Alive = now()
						writeRecord(id, record)
					end
				end)
			end
			binding = false
		end
		if id ~= boundId or not record or not table.find(record.Members, player.UserId) then
			bounce(player, "Ты не участник этой экспедиции. Возвращаем в Бюро.")
			return
		end
		self:AddToContext(player, ctx)
	end

	services.PlayerDataService:OnLoaded(onLoaded)
end

---------------------------------------------------------------------------
-- Контекст экспедиции (общий для обоих режимов)
---------------------------------------------------------------------------

local localSlots = {} -- Studio: занятые места под миры

function ExpeditionService:CreateContext(expeditionId: string, memberIds: { number }, origin: Vector3)
	local ctx = {
		Id = expeditionId,
		Members = {},
		Allowed = {},
		StartedAt = now(),
		Progress = {}, -- [player] = { Resources, Puzzles }
		Completed = {},
	}
	for _, userId in memberIds do
		ctx.Allowed[userId] = true
	end
	ctx.World = services.WorldService:CreateWorld(ctx, origin)
	self.Contexts[expeditionId] = ctx
	return ctx
end

function ExpeditionService:LaunchLocal(expeditionId: string, members: { Player }): boolean
	local slot = 1
	while localSlots[slot] do
		slot += 1
	end
	if slot > 3 then
		for _, p in members do
			services.SecurityService:Notify(p, "Все порталы заняты, попробуй через минуту.", "Error")
		end
		return false
	end
	localSlots[slot] = expeditionId
	local userIds = {}
	for _, p in members do
		table.insert(userIds, p.UserId)
	end
	local origin = CFG.StudioWorldOrigin + Vector3.new((slot - 1) * 1500, 0, 0)
	local ctx = self:CreateContext(expeditionId, userIds, origin)
	ctx.Slot = slot
	for _, p in members do
		local d = services.PlayerDataService:Get(p)
		if d then
			d.Expedition = { Id = expeditionId, Rewarded = false }
			services.PlayerDataService:Changed(p, "Expedition")
		end
		services.SecurityService:Fire(p, "Effect", "PortalEnter", {})
	end
	task.wait(1.2) -- время на эффект портала
	for _, p in members do
		if p.Parent then
			self:AddToContext(p, ctx)
		end
	end
	return true
end

function ExpeditionService:CountMembers(ctx): number
	local n = 0
	for _ in ctx.Members do
		n += 1
	end
	return n
end

function ExpeditionService:AddToContext(player: Player, ctx)
	if not ctx.Allowed[player.UserId] then
		return
	end
	ctx.Members[player] = true
	ctx.Progress[player] = ctx.Progress[player] or { Resources = 0, Puzzles = 0 }
	self.PlayerContext[player] = ctx
	local d = services.PlayerDataService:Get(player)
	if d and d.Expedition.Id ~= ctx.Id then
		d.Expedition = { Id = ctx.Id, Rewarded = false }
		services.PlayerDataService:Changed(player, "Expedition")
	end

	local function placeCharacter(character)
		local spawnCf = ctx.World.Spawn
		pcall(function()
			player:RequestStreamAroundAsync(spawnCf.Position, 5)
		end)
		character:PivotTo(spawnCf * CFrame.new(math.random(-6, 6), 3, math.random(-4, 4)))
	end
	if ctx.CharacterConn and ctx.CharacterConn[player] then
		ctx.CharacterConn[player]:Disconnect()
	end
	ctx.CharacterConn = ctx.CharacterConn or {}
	ctx.CharacterConn[player] = player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 5)
		task.wait(0.1)
		if self.PlayerContext[player] == ctx then
			placeCharacter(character)
		end
	end)
	if player.Character then
		placeCharacter(player.Character)
	end

	services.QuestService:Record(player, "ExpeditionStart", 1)
	services.WorldService:OnPlayerEntered(ctx, player)
	self:SendInfo(ctx)
	-- Сообщаем остальным участникам
	for member in ctx.Members do
		if member ~= player then
			services.SecurityService:Notify(member, player.DisplayName .. " в экспедиции!", "Info", "🧊")
		end
	end
end

function ExpeditionService:SendInfo(ctx)
	local names = {}
	for member in ctx.Members do
		table.insert(names, member.DisplayName)
	end
	for member in ctx.Members do
		services.SecurityService:Fire(member, "Expedition", {
			Active = true,
			Id = ctx.Id,
			World = "Fridge",
			Members = names,
			Origin = ctx.World.Origin,
			LocalMode = self.LocalMode,
		})
	end
end

function ExpeditionService:RemoveFromContext(player: Player, ctx)
	ctx.Members[player] = nil
	self.PlayerContext[player] = nil
	if ctx.CharacterConn and ctx.CharacterConn[player] then
		ctx.CharacterConn[player]:Disconnect()
		ctx.CharacterConn[player] = nil
	end
	services.WorldService:OnPlayerLeft(ctx, player)
	if player.Parent then
		services.SecurityService:Fire(player, "Expedition", nil)
	end
	if next(ctx.Members) == nil and self.LocalMode then
		-- В Studio чистим мир, когда все ушли
		task.delay(3, function()
			if next(ctx.Members) == nil and self.Contexts[ctx.Id] == ctx then
				services.WorldService:DestroyWorld(ctx)
				self.Contexts[ctx.Id] = nil
				if ctx.Slot then
					localSlots[ctx.Slot] = nil
				end
			end
		end)
	else
		self:SendInfo(ctx)
	end
end

function ExpeditionService:GetContext(player: Player)
	return self.PlayerContext[player]
end

-- Завершение через выходной портал: награда один раз за экспедицию
function ExpeditionService:Complete(player: Player)
	local ctx = self.PlayerContext[player]
	local d = services.PlayerDataService:Get(player)
	if not ctx or not d then
		return
	end
	local progress = ctx.Progress[player]
	local earned = progress and (progress.Resources >= 3 or progress.Puzzles >= 1)
	if earned and not d.Expedition.Rewarded and d.Expedition.Id == ctx.Id then
		d.Expedition.Rewarded = true
		services.PlayerDataService:Changed(player, "Expedition")
		local teammates = self:CountMembers(ctx) - 1
		local coins = 100 + progress.Resources * 5 + progress.Puzzles * 40 + teammates * 30
		local xp = Levels.XpRewards.ExpeditionComplete + teammates * Levels.XpRewards.CoopBonusPerTeammate
		services.EconomyService:Grant(player, { Coins = coins, Xp = xp }, "Экспедиция завершена")
		services.QuestService:Record(player, "ExpeditionComplete", 1)
	elseif not earned then
		services.SecurityService:Notify(player, "Возвращаемся без награды: в следующий раз собери 3 ресурса или реши загадку.", "Info", "🧭")
	end
	self:ReturnPlayer(player, ctx, true)
end

function ExpeditionService:ReturnPlayer(player: Player, ctx, completed: boolean)
	services.SecurityService:Fire(player, "Effect", "PortalEnter", {})
	if self.LocalMode then
		task.wait(1)
		self:RemoveFromContext(player, ctx)
		local lobbySpawn = services.WorldService:LobbySpawn()
		if player.Character and lobbySpawn then
			pcall(function()
				player:RequestStreamAroundAsync(lobbySpawn.Position, 5)
			end)
			player.Character:PivotTo(lobbySpawn * CFrame.new(math.random(-5, 5), 3, math.random(-3, 3)))
		end
		services.SecurityService:Fire(player, "Effect", "BackInLobby", { Completed = completed })
	else
		-- Сохраняем перед телепортом: следующий сервер загрузит свежие данные
		services.PlayerDataService:SaveProfile(player, false)
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, { player })
		end)
		if not ok then
			services.SecurityService:Notify(player, "Портал в Бюро не открылся, попробуй ещё раз.", "Error")
			warn("[Expedition] Возврат: " .. tostring(err))
		end
	end
end

return ExpeditionService
