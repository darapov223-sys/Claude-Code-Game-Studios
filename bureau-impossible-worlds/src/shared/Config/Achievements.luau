--[[
	Achievements — постоянные достижения. Stat — счётчик из профиля игрока
	(Stats[имя]), Target — сколько нужно. Награда выдаётся один раз.
]]

local Achievements = {}

Achievements.List = {
	{ Id = "A_FirstSteps", Title = "Первые шаги", Description = "Заверши первую экспедицию.", Stat = "ExpeditionComplete", Target = 1, Reward = { Coins = 100, Xp = 50 }, Icon = "🧭" },
	{ Id = "A_Collector10", Title = "Собиратель", Description = "Собери 100 ресурсов.", Stat = "Collect:Any", Target = 100, Reward = { Coins = 300, Xp = 150 }, Icon = "❄️" },
	{ Id = "A_Scanner", Title = "Глаз Бюро", Description = "Найди 25 аномалий.", Stat = "Scan", Target = 25, Reward = { Coins = 300, Crystals = 2, Xp = 200 }, Icon = "📡" },
	{ Id = "A_Puzzles", Title = "Решатель тайн", Description = "Реши 10 загадок.", Stat = "PuzzleSolved:Any", Target = 10, Reward = { Coins = 400, Crystals = 3, Xp = 250 }, Icon = "🧩" },
	{ Id = "A_Team", Title = "Лучшая команда", Description = "Пройди 5 совместных испытаний.", Stat = "CoopChallenge", Target = 5, Reward = { Coins = 500, Crystals = 3, Xp = 300 }, Icon = "🤝" },
	{ Id = "A_Pets3", Title = "Друг существ", Description = "Собери 3 существа.", Stat = "PetObtained:Any", Target = 3, Reward = { Coins = 400, Xp = 250 }, Icon = "🐾" },
	{ Id = "A_Explorer", Title = "Опытный исследователь", Description = "Заверши 10 экспедиций.", Stat = "ExpeditionComplete", Target = 10, Reward = { Coins = 800, Crystals = 5, Xp = 500, Pet = "Khromik" }, Icon = "🏅" },
	{ Id = "A_AllZones", Title = "Весь мир холодильника", Description = "Открой все 5 зон.", Stat = "ZoneDiscovered:Any", Target = 5, Reward = { Coins = 1000, Crystals = 8, Xp = 600 }, Icon = "🗺️" },
	{ Id = "A_Helper", Title = "Добрая душа", Description = "Помоги другим игрокам 10 раз.", Stat = "HelpPlayer", Target = 10, Reward = { Coins = 500, Xp = 300 }, Icon = "💙" },
}

return Achievements
