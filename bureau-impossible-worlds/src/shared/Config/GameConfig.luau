--[[
	GameConfig — главные настройки игры. Все важные числа меняются здесь,
	а не внутри кода систем.
]]

local GameConfig = {}

GameConfig.Version = "0.1.0"

-- Сохранения
GameConfig.Data = {
	StoreName = "BureauPlayerData_v1",
	AutosaveInterval = 120, -- секунд между автосохранениями
	MaxRetries = 5, -- попыток на одну операцию DataStore
	RetryBaseDelay = 1, -- секунд, растёт вдвое с каждой попыткой
	SessionLockTimeout = 600, -- через сколько секунд чужая "зависшая" блокировка считается мёртвой
	LockWaitAttempts = 6, -- сколько раз ждать освобождения блокировки при входе
	LockWaitDelay = 5,
}

-- Экспедиции
GameConfig.Expedition = {
	MaxTeamSize = 4,
	InviteLifetime = 60, -- секунд живёт приглашение
	TeleportRetries = 3,
	TeleportRetryDelay = 3,
	CountdownSeconds = 3,
	MemoryStoreName = "BureauExpeditions_v1",
	MemoryStoreTTL = 60 * 60, -- запись об экспедиции живёт час
	ArrivalGraceSeconds = 90, -- сколько ждать опоздавших участников на сервере экспедиции
	-- Если сервер экспедиции пуст дольше этого, он перестаёт ждать и закрывается сам
	EmptyServerShutdown = 120,
	-- Координаты, где строится ледяной мир в Studio-режиме (в одном сервере с лобби)
	StudioWorldOrigin = Vector3.new(0, 0, 4000),
	-- Координаты ледяного мира на отдельном сервере экспедиции
	ServerWorldOrigin = Vector3.new(0, 0, 0),
}

-- Лобби
GameConfig.Lobby = {
	Origin = Vector3.new(0, 0, 0),
	SpawnOffset = Vector3.new(0, 4, 70),
	BasePlotCount = 8,
}

-- Безопасность / антиспам
GameConfig.Security = {
	DefaultRatePerSecond = 6, -- обычный лимит запросов на одно действие
	BurstAllowance = 10,
	MaxStringLength = 64,
	InteractDistance = 14, -- максимальная дистанция до объекта для действий через Remote
}

-- Инструменты
GameConfig.ToolCooldowns = {
	Scanner = 2.5,
	Compass = 3,
	Lantern = 0.5,
}

-- Совместная загадка "Четыре кристалла"
GameConfig.CoopCrystals = {
	-- Сколько кристаллов нужно активировать одновременно: min(игроков в экспедиции, 4)
	ChargeSecondsSolo = 12, -- соло: зажжённый кристалл держит заряд дольше
	ChargeSecondsTeam = 4, -- в команде нужно действовать почти одновременно
}

-- Ежедневные награды (цикл 7 дней)
GameConfig.DailyRewards = {
	{ Coins = 100 },
	{ Coins = 150 },
	{ Coins = 200, Crystals = 2 },
	{ Coins = 250 },
	{ Coins = 300, Crystals = 3 },
	{ Coins = 400 },
	{ Coins = 600, Crystals = 8, Cosmetic = "Trail_Aurora" },
}

-- Таблицы лидеров
GameConfig.Leaderboards = {
	RefreshInterval = 120,
	Size = 10,
	Stores = {
		Level = "BureauLB_Level_v1",
		Creatures = "BureauLB_Creatures_v1",
	},
}

-- Монетизация (0 = не настроено, такие товары скрыты в магазине)
GameConfig.Monetization = {
	GamePasses = {
		Supporter = 0, -- косметика: золотой след и значок "Друг Бюро"
	},
	DeveloperProducts = {
		LobbyFireworks = 0, -- салют в лобби для всех игроков (чистая косметика)
	},
}

return GameConfig
