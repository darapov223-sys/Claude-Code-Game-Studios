--[[
	Levels — уровни игрока 1..50 и награды за опыт.
	Кривая специально быстрая в начале: первые 3–4 уровня за первую экспедицию.
]]

local Levels = {}

Levels.MaxLevel = 50

-- Сколько XP нужно, чтобы перейти с уровня level на level + 1
function Levels.XpToNext(level: number): number
	if level >= Levels.MaxLevel then
		return math.huge
	end
	return math.floor(60 + 30 * (level ^ 1.45))
end

-- Сколько XP даётся за событие
Levels.XpRewards = {
	ResourceCollected = 4,
	AnomalyScanned = 10,
	ZoneDiscovered = 60,
	PuzzleSolved = 90,
	CreatureFound = 120,
	CreatureRescued = 200,
	SecretFound = 80,
	ExpeditionComplete = 150,
	CoopBonusPerTeammate = 25, -- за каждого товарища по команде при завершении
	QuestComplete = 0, -- XP за задание указан в самом задании
}

-- Что открывается на уровнях (показывается в уведомлении о новом уровне)
Levels.Unlocks = {
	[2] = "Улучшения фонаря и экстрактора",
	[3] = "Улучшение сканера: редкие аномалии",
	[4] = "Улучшение компаса: секреты",
	[5] = "Новые украшения базы в магазине",
	[6] = "Фонарь 3 уровня",
	[7] = "Экстрактор 3 уровня",
	[8] = "Сканер 3 уровня: секреты",
	[9] = "Компас 3 уровня: путь к драконьей пещере",
	[10] = "Титул «Опытный исследователь»",
	[15] = "Золотые рамки профиля",
	[20] = "Титул «Мастер аномалий»",
	[30] = "Титул «Легенда Бюро»",
	[50] = "Титул «Директор невозможного»",
}

Levels.Titles = {
	{ Level = 1, Title = "Стажёр Бюро" },
	{ Level = 5, Title = "Младший исследователь" },
	{ Level = 10, Title = "Опытный исследователь" },
	{ Level = 20, Title = "Мастер аномалий" },
	{ Level = 30, Title = "Легенда Бюро" },
	{ Level = 50, Title = "Директор невозможного" },
}

function Levels.TitleFor(level: number): string
	local title = Levels.Titles[1].Title
	for _, entry in Levels.Titles do
		if level >= entry.Level then
			title = entry.Title
		end
	end
	return title
end

return Levels
