--[[
	DataSchema — формат сохранения игрока, значения по умолчанию
	и безопасное "дополнение" старых сохранений новыми полями.
	Чистая логика без сервисов Roblox — покрыта юнит-тестами.
]]

local DataSchema = {}

DataSchema.Version = 1

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for k, v in value do
		result[k] = deepCopy(v)
	end
	return result
end
DataSchema.DeepCopy = deepCopy

DataSchema.Default = {
	Version = 1,
	Level = 1,
	Xp = 0,
	Coins = 0,
	Crystals = 0,
	Inventory = {}, -- [itemId] = количество
	Pets = {}, -- [petId] = { Level, Treats, Form, Skin }
	ActivePet = "",
	Tools = { Scanner = 1, Lantern = 1, Extractor = 1, Compass = 1 },
	Stats = {}, -- [событие] = счётчик (для заданий/достижений)
	Story = { Index = 1, Progress = 0 },
	Daily = { Day = 0, Quests = {} },
	Weekly = { Week = 0, Quests = {} },
	Achievements = {}, -- [id] = true, если награда выдана
	DailyReward = { LastDay = 0, Streak = 0 },
	Discovered = { Zones = {}, Creatures = {} },
	Secrets = {}, -- [secretId] = true
	Cosmetics = { Owned = {}, Trail = "", Emotes = {} },
	Base = { Decor = {} }, -- [номер слота как строка] = itemId
	Settings = { Music = 0.6, Sfx = 0.8, LowGraphics = false, CameraShake = true },
	IntroDone = false,
	Purchases = {}, -- последние обработанные покупки (PurchaseId), защита от двойной выдачи
	Expedition = { Id = "", Rewarded = false }, -- текущая экспедиция (для защиты от повторной награды)
	Meta = { Created = 0, LastSave = 0, SaveCount = 0 },
}

-- Добавляет недостающие поля из шаблона, не трогая существующие значения.
local function reconcile(target, template)
	for key, defaultValue in template do
		local current = target[key]
		if current == nil then
			target[key] = deepCopy(defaultValue)
		elseif type(defaultValue) == "table" and type(current) == "table" then
			-- Пустые шаблонные таблицы (словари) не навязываем внутрь
			if next(defaultValue) ~= nil then
				reconcile(current, defaultValue)
			end
		elseif type(defaultValue) ~= type(current) then
			-- Повреждённое поле неверного типа заменяем значением по умолчанию
			target[key] = deepCopy(defaultValue)
		end
	end
	return target
end

function DataSchema.New(now: number)
	local data = deepCopy(DataSchema.Default)
	data.Meta.Created = now
	return data
end

function DataSchema.Reconcile(data)
	if type(data) ~= "table" then
		return deepCopy(DataSchema.Default)
	end
	reconcile(data, DataSchema.Default)
	-- Ограничения на числа, чтобы повреждённое сохранение не ломало игру
	data.Level = math.clamp(math.floor(data.Level), 1, 50)
	data.Xp = math.max(0, math.floor(data.Xp))
	data.Coins = math.max(0, math.floor(data.Coins))
	data.Crystals = math.max(0, math.floor(data.Crystals))
	data.Version = DataSchema.Version
	return data
end

-- Хранить не больше N последних покупок
DataSchema.MaxPurchaseHistory = 60

return DataSchema
