--[[
	Tools — инструменты исследователя и их улучшения.
	Каждый уровень реально меняет поведение (это читают серверные системы).
]]

local Tools = {}

Tools.List = {
	Scanner = {
		Name = "Аномальный сканер",
		Description = "Показывает аномалии рядом. Улучшенный видит редкие находки и секреты.",
		Key = Enum.KeyCode.Q,
		Gamepad = Enum.KeyCode.ButtonX,
		Levels = {
			{ Radius = 45, ShowsRare = false, ShowsSecrets = false },
			{ Radius = 75, ShowsRare = true, ShowsSecrets = false, Cost = { Coins = 400, Crystals = 3 }, RequiredLevel = 3 },
			{ Radius = 110, ShowsRare = true, ShowsSecrets = true, Cost = { Coins = 1200, Crystals = 10 }, RequiredLevel = 8 },
		},
	},
	Lantern = {
		Name = "Энергетический фонарь",
		Description = "Освещает тёмные пещеры и показывает предметы подо льдом.",
		Key = Enum.KeyCode.F,
		Gamepad = Enum.KeyCode.ButtonY,
		Levels = {
			{ Range = 18, Brightness = 2, RevealsUnderIce = false },
			{ Range = 28, Brightness = 3, RevealsUnderIce = true, Cost = { Coins = 300, Crystals = 2 }, RequiredLevel = 2 },
			{ Range = 40, Brightness = 4, RevealsUnderIce = true, Cost = { Coins = 900, Crystals = 8 }, RequiredLevel = 6 },
		},
	},
	Extractor = {
		Name = "Кристаллический экстрактор",
		Description = "Добывает ресурсы. Улучшенный добывает больше и справляется с прочными кристаллами.",
		Levels = {
			{ HoldSeconds = 1.2, Yield = 1, Hardness = 1 },
			{ HoldSeconds = 0.8, Yield = 2, Hardness = 2, Cost = { Coins = 350, Crystals = 2 }, RequiredLevel = 2 },
			{ HoldSeconds = 0.5, Yield = 3, Hardness = 3, Cost = { Coins = 1000, Crystals = 8 }, RequiredLevel = 7 },
		},
	},
	Compass = {
		Name = "Компас аномалий",
		Description = "Указывает на ближайшее скрытое существо или секрет.",
		Key = Enum.KeyCode.R,
		Gamepad = Enum.KeyCode.ButtonL1,
		Levels = {
			{ Range = 160, FindsSecrets = false, FindsDragonCave = false },
			{ Range = 260, FindsSecrets = true, FindsDragonCave = false, Cost = { Coins = 600, Crystals = 5 }, RequiredLevel = 4 },
			{ Range = 400, FindsSecrets = true, FindsDragonCave = true, Cost = { Coins = 1500, Crystals = 12 }, RequiredLevel = 9 },
		},
	},
}

Tools.Order = { "Scanner", "Lantern", "Extractor", "Compass" }

function Tools.GetLevelData(toolId: string, level: number)
	local def = Tools.List[toolId]
	if not def then
		return nil
	end
	local clamped = math.clamp(level, 1, #def.Levels)
	return def.Levels[clamped]
end

return Tools
