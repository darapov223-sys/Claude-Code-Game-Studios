--[[
	Quests — сюжетные, ежедневные и недельные задания.

	Event — имя игрового события, которое двигает прогресс. Список событий:
	  Intro                     — вступление просмотрено
	  ExpeditionStart           — экспедиция началась
	  ZoneDiscovered:<Zone>     — открыта зона (FrozenValley, CrystalCave, IceForest, FrozenLake, DragonCave)
	  ZoneDiscovered:Any
	  Collect:<ItemId> / Collect:Any
	  Scan                      — найдена аномалия сканером
	  PuzzleSolved:<Id> / PuzzleSolved:Any
	  PetObtained:<PetId> / PetObtained:Any / PetObtained:RarePlus
	  ExpeditionComplete
	  CoopChallenge             — совместное испытание (2+ игрока)
	  HelpPlayer                — помощь другому игроку (общая загадка или «дай пять» в лобби)
]]

local Quests = {}

-- Сюжет идёт строго по порядку
Quests.Story = {
	{
		Id = "S1_Intro",
		Title = "Аномалия в холодильнике",
		Description = "Послушай доктора Нору и подойди к терминалу экспедиций.",
		Event = "Intro",
		Target = 1,
		Reward = { Coins = 50, Xp = 40 },
	},
	{
		Id = "S2_FirstExpedition",
		Title = "Внутрь холодильника",
		Description = "Начни свою первую экспедицию через терминал.",
		Event = "ExpeditionStart",
		Target = 1,
		Reward = { Coins = 50, Xp = 60 },
	},
	{
		Id = "S3_Valley",
		Title = "Изучить ледяную долину",
		Description = "Собери 5 снежных осколков во Frozen Valley.",
		Event = "Collect:SnowShard",
		Target = 5,
		Reward = { Coins = 80, Xp = 80 },
	},
	{
		Id = "S4_FirstCrystal",
		Title = "Первый кристалл",
		Description = "Найди сканером аномалию в долине.",
		Event = "Scan",
		Target = 1,
		Reward = { Coins = 60, Crystals = 1, Xp = 80 },
	},
	{
		Id = "S5_OpenCave",
		Title = "Открыть кристаллическую пещеру",
		Description = "Зажги ледяные тотемы в правильном порядке.",
		Event = "PuzzleSolved:TotemSequence",
		Target = 1,
		Reward = { Coins = 100, Xp = 120 },
	},
	{
		Id = "S6_Mystery",
		Title = "Разгадать первую тайну",
		Description = "Активируй кристаллы резонанса в глубине пещеры.",
		Event = "PuzzleSolved:ResonanceCrystals",
		Target = 1,
		Reward = { Coins = 120, Crystals = 2, Xp = 150 },
	},
	{
		Id = "S7_RescueKreemi",
		Title = "Найти Крими",
		Description = "Освободи Крими из ледяной ловушки.",
		Event = "PetObtained:Kreemi",
		Target = 1,
		Reward = { Coins = 200, Crystals = 3, Xp = 250 },
	},
	{
		Id = "S8_Return",
		Title = "Домой, в Бюро",
		Description = "Заверши экспедицию через выходной портал.",
		Event = "ExpeditionComplete",
		Target = 1,
		Reward = { Coins = 150, Xp = 150 },
	},
	{
		Id = "S9_Forest",
		Title = "Тропы ледяного леса",
		Description = "Открой Ice Forest и собери 3 морозоцвета.",
		Event = "Collect:FrostBloom",
		Target = 3,
		Reward = { Coins = 150, Xp = 180 },
	},
	{
		Id = "S10_Lake",
		Title = "Тайна замёрзшего озера",
		Description = "Найди реликвию подо льдом Frozen Lake (нужен фонарь 2 уровня).",
		Event = "Collect:LakeRelic",
		Target = 1,
		Reward = { Coins = 200, Crystals = 3, Xp = 220 },
	},
	{
		Id = "S11_Runes",
		Title = "Три руны",
		Description = "Собери 3 руны дракона в разных зонах.",
		Event = "Collect:DragonRune",
		Target = 3,
		Reward = { Coins = 300, Crystals = 5, Xp = 300 },
	},
	{
		Id = "S12_Dragon",
		Title = "Секрет ледяного дракона",
		Description = "Войди в секретную пещеру дракона.",
		Event = "ZoneDiscovered:DragonCave",
		Target = 1,
		Reward = { Coins = 500, Crystals = 10, Xp = 500 },
	},
}

-- Пул ежедневных заданий: каждый день игроку выпадает 3
Quests.DailyPool = {
	{ Id = "D_Shards", Title = "Сборщик снега", Description = "Собери 15 любых ресурсов.", Event = "Collect:Any", Target = 15, Reward = { Coins = 120, Xp = 80 } },
	{ Id = "D_Crystals", Title = "Кристальная смена", Description = "Добудь 6 светящихся кристаллов.", Event = "Collect:GlowCrystal", Target = 6, Reward = { Coins = 150, Crystals = 1, Xp = 100 } },
	{ Id = "D_Scan", Title = "Охотник за аномалиями", Description = "Найди сканером 3 аномалии.", Event = "Scan", Target = 3, Reward = { Coins = 120, Xp = 90 } },
	{ Id = "D_Help", Title = "Командный игрок", Description = "Помоги другому игроку.", Event = "HelpPlayer", Target = 1, Reward = { Coins = 100, Crystals = 1, Xp = 80 } },
	{ Id = "D_Expedition", Title = "Рабочий день", Description = "Заверши экспедицию.", Event = "ExpeditionComplete", Target = 1, Reward = { Coins = 200, Xp = 150 } },
	{ Id = "D_Puzzle", Title = "Головоломщик", Description = "Реши 2 загадки.", Event = "PuzzleSolved:Any", Target = 2, Reward = { Coins = 150, Xp = 120 } },
	{ Id = "D_Berries", Title = "Угощение для друзей", Description = "Собери 5 ледяных ягод.", Event = "Collect:IceBerry", Target = 5, Reward = { Coins = 100, Xp = 70 } },
}
Quests.DailyCount = 3

-- Пул недельных испытаний: каждую неделю выпадает 2
Quests.WeeklyPool = {
	{ Id = "W_Zones", Title = "Картограф", Description = "Открой 4 зоны ледяного мира.", Event = "ZoneDiscovered:Any", Target = 4, Reward = { Coins = 600, Crystals = 4, Xp = 400 } },
	{ Id = "W_Rare", Title = "Редкая находка", Description = "Получи редкое (или лучше) существо.", Event = "PetObtained:RarePlus", Target = 1, Reward = { Coins = 700, Crystals = 5, Xp = 450 } },
	{ Id = "W_Coop", Title = "Сила команды", Description = "Пройди 3 совместных испытания.", Event = "CoopChallenge", Target = 3, Reward = { Coins = 800, Crystals = 6, Xp = 500 } },
	{ Id = "W_Expeditions", Title = "Неутомимый", Description = "Заверши 5 экспедиций.", Event = "ExpeditionComplete", Target = 5, Reward = { Coins = 900, Crystals = 6, Xp = 600 } },
}
Quests.WeeklyCount = 2

return Quests
