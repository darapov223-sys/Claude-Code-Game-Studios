--[[
	PlayerDataService — загрузка и сохранение прогресса (DataStoreService).

	Защита данных:
	  * Блокировка сессии: профиль "занят" сервером, который его загрузил.
	    Другой сервер (например, после телепорта) ждёт, пока блокировку снимут.
	    Это защищает от дублирования предметов при быстрой смене серверов.
	  * Все записи через UpdateAsync с повторными попытками и растущей паузой.
	  * Автосохранение раз в GameConfig.Data.AutosaveInterval секунд,
	    сохранение при выходе и при закрытии сервера (BindToClose).
	  * Учитываем лимиты запросов DataStore (GetRequestBudgetForRequestType).
	  * Если данные не удалось загрузить — игрок не играет на пустом профиле
	    (иначе пустой профиль перезаписал бы настоящий), а получает сообщение.

	В Studio без доступа к API (Game Settings → Security → Enable Studio Access
	to API Services) сервис переключается в режим "в памяти" и пишет об этом.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local DataSchema = require(Shared.Logic.DataSchema)

local CFG = GameConfig.Data

local PlayerDataService = {}
PlayerDataService.Profiles = {} -- [player] = { Data, Dirty = {}, Loaded, Saving }
PlayerDataService.MemoryMode = false
PlayerDataService.LoadedCallbacks = {}
PlayerDataService.LeavingCallbacks = {}

local services
local store
local memoryStore = {} -- для режима без DataStore

local function keyFor(userId: number): string
	return "Player_" .. userId
end

local function retry(label: string, fn)
	local delay = CFG.RetryBaseDelay
	local lastErr
	for attempt = 1, CFG.MaxRetries do
		local ok, a, b = pcall(fn)
		if ok then
			return true, a, b
		end
		lastErr = a
		warn(string.format("[Data] %s: попытка %d не удалась: %s", label, attempt, tostring(a)))
		if attempt < CFG.MaxRetries then
			task.wait(delay)
			delay *= 2
		end
	end
	return false, lastErr
end

local function waitForBudget(requestType)
	if PlayerDataService.MemoryMode then
		return
	end
	local deadline = os.clock() + 10
	while DataStoreService:GetRequestBudgetForRequestType(requestType) < 1 and os.clock() < deadline do
		task.wait(0.5)
	end
end

function PlayerDataService:Init(registry)
	services = registry
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(CFG.StoreName)
	end)
	if ok then
		store = result
		-- В Studio проверяем, разрешён ли доступ к API
		if RunService:IsStudio() then
			local probeOk, probeErr = pcall(function()
				return store:GetAsync("__probe")
			end)
			if not probeOk then
				warn("[Data] DataStore недоступен в Studio (" .. tostring(probeErr) .. "). Режим 'в памяти': прогресс не сохранится после остановки теста.")
				self.MemoryMode = true
			end
		end
	else
		warn("[Data] Не удалось получить DataStore: " .. tostring(result) .. ". Режим 'в памяти'.")
		self.MemoryMode = true
	end
end

function PlayerDataService:Start()
	Players.PlayerAdded:Connect(function(player)
		self:LoadProfile(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(self.LoadProfile, self, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		self:ReleaseProfile(player)
	end)

	-- Отправка изменений клиентам пачкой, а не на каждое действие
	task.spawn(function()
		while true do
			task.wait(0.15)
			for player, profile in self.Profiles do
				if profile.Loaded and next(profile.Dirty) then
					local dirty = profile.Dirty
					profile.Dirty = {}
					for key in dirty do
						services.SecurityService:Fire(player, "Data", key, profile.Data[key])
					end
				end
			end
		end
	end)

	-- Автосохранение
	task.spawn(function()
		while true do
			task.wait(CFG.AutosaveInterval)
			for player, profile in self.Profiles do
				if profile.Loaded and not profile.Saving then
					task.spawn(self.SaveProfile, self, player, false)
				end
				task.wait(0.2) -- растягиваем запросы во времени
			end
		end
	end)

	game:BindToClose(function()
		if self.MemoryMode then
			return
		end
		local pending = 0
		for player in self.Profiles do
			pending += 1
			task.spawn(function()
				self:SaveProfile(player, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

function PlayerDataService:OnLoaded(callback)
	table.insert(self.LoadedCallbacks, callback)
	-- Для тех, кто уже загружен
	for player, profile in self.Profiles do
		if profile.Loaded then
			task.spawn(callback, player, profile.Data)
		end
	end
end

function PlayerDataService:OnLeaving(callback)
	table.insert(self.LeavingCallbacks, callback)
end

function PlayerDataService:IsLoaded(player: Player): boolean
	local profile = self.Profiles[player]
	return profile ~= nil and profile.Loaded == true
end

-- Данные игрока (изменять можно только на сервере, затем вызвать Changed)
function PlayerDataService:Get(player: Player)
	local profile = self.Profiles[player]
	if profile and profile.Loaded then
		return profile.Data
	end
	return nil
end

-- Отметить, что поле профиля изменилось — клиент получит обновление
function PlayerDataService:Changed(player: Player, key: string)
	local profile = self.Profiles[player]
	if profile and profile.Loaded then
		profile.Dirty[key] = true
	end
end

function PlayerDataService:LoadProfile(player: Player)
	if self.Profiles[player] then
		return
	end
	local profile = { Data = nil, Dirty = {}, Loaded = false, Saving = false }
	self.Profiles[player] = profile
	local userId = player.UserId
	local key = keyFor(userId)
	local now = os.time()

	local data
	if self.MemoryMode then
		data = memoryStore[key] and DataSchema.DeepCopy(memoryStore[key]) or DataSchema.New(now)
	else
		for attempt = 1, CFG.LockWaitAttempts do
			local lockedByOther = false
			waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
			local ok, result = retry("Загрузка " .. userId, function()
				return store:UpdateAsync(key, function(old)
					lockedByOther = false
					if type(old) == "table" and type(old.Lock) == "table" then
						local lock = old.Lock
						local fresh = (os.time() - (lock.Time or 0)) < CFG.SessionLockTimeout
						if lock.JobId ~= game.JobId and fresh then
							lockedByOther = true
							return nil -- не трогаем запись, ждём
						end
					end
					local value = type(old) == "table" and old or DataSchema.New(now)
					value.Lock = { JobId = game.JobId, Time = os.time() }
					return value, { userId }
				end)
			end)
			if not ok then
				break
			end
			if not lockedByOther then
				data = result
				break
			end
			if not player.Parent then
				break
			end
			task.wait(CFG.LockWaitDelay)
		end
	end

	if not player.Parent then
		-- Игрок ушёл во время загрузки: снимаем нашу блокировку
		self.Profiles[player] = nil
		if data and not self.MemoryMode then
			task.spawn(function()
				retry("Снятие блокировки " .. userId, function()
					return store:UpdateAsync(key, function(old)
						if type(old) == "table" and old.Lock and old.Lock.JobId == game.JobId then
							old.Lock = nil
							return old, { userId }
						end
						return nil
					end)
				end)
			end)
		end
		return
	end

	if not data then
		self.Profiles[player] = nil
		player:Kick("Не удалось загрузить твой прогресс. Он в безопасности — попробуй зайти через минуту.")
		return
	end

	data.Lock = nil
	data = DataSchema.Reconcile(data)
	profile.Data = data
	profile.Loaded = true

	-- Сначала отдаём клиенту полный профиль, потом вызываем системы
	services.SecurityService:Fire(player, "Data", "*", data)
	for _, callback in self.LoadedCallbacks do
		task.spawn(callback, player, data)
	end
end

-- Сохраняет профиль. release = снять блокировку (выход игрока / закрытие сервера)
function PlayerDataService:SaveProfile(player: Player, release: boolean): boolean
	local profile = self.Profiles[player]
	if not profile or not profile.Loaded then
		return false
	end
	-- Ждём, если сохранение уже идёт
	local waitUntil = os.clock() + 15
	while profile.Saving and os.clock() < waitUntil do
		task.wait(0.1)
	end
	profile.Saving = true
	local userId = player.UserId
	local key = keyFor(userId)
	local data = profile.Data
	data.Meta.LastSave = os.time()
	data.Meta.SaveCount += 1

	local success
	if self.MemoryMode then
		memoryStore[key] = DataSchema.DeepCopy(data)
		success = true
	else
		waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
		local snapshot = DataSchema.DeepCopy(data)
		local stolen = false
		success = retry("Сохранение " .. userId, function()
			return store:UpdateAsync(key, function(old)
				stolen = false
				if type(old) == "table" and type(old.Lock) == "table" and old.Lock.JobId ~= game.JobId then
					local fresh = (os.time() - (old.Lock.Time or 0)) < CFG.SessionLockTimeout
					if fresh then
						-- Профиль уже открыт на другом сервере — не перезаписываем
						stolen = true
						return nil
					end
				end
				if release then
					snapshot.Lock = nil
				else
					snapshot.Lock = { JobId = game.JobId, Time = os.time() }
				end
				return snapshot, { userId }
			end)
		end)
		if stolen then
			warn("[Data] Профиль " .. userId .. " занят другим сервером, сохранение пропущено")
			success = false
		end
	end
	profile.Saving = false
	return success == true
end

function PlayerDataService:ReleaseProfile(player: Player)
	local profile = self.Profiles[player]
	if not profile then
		return
	end
	if profile.Loaded then
		for _, callback in self.LeavingCallbacks do
			local ok, err = pcall(callback, player, profile.Data)
			if not ok then
				warn("[Data] Ошибка при выходе игрока: " .. tostring(err))
			end
		end
		self:SaveProfile(player, true)
	end
	self.Profiles[player] = nil
end

return PlayerDataService
