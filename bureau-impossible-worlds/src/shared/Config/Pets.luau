--[[
	Pets — все существа игры. Чтобы добавить новое существо:
	1) добавьте запись в Pets.List,
	2) укажите, где его можно найти (Source),
	3) при желании добавьте точку появления в мире (World/IceWorldBuilder).

	Stats влияют на игру:
	  Luck  — +% к монетам за сбор ресурсов
	  Sense — +метры к радиусу сканера
	  Glow  — +метры к радиусу света фонаря
	Каждый уровень питомца умножает статы на (1 + LevelStatBonus * (уровень - 1)).
]]

local Pets = {}

Pets.MaxLevel = 10
Pets.LevelStatBonus = 0.12
-- Угощения ("Ice Berries") нужны, чтобы прокачать питомца.
Pets.TreatsPerLevel = function(level: number): number
	return 2 + level * 2
end

Pets.Rarities = {
	Common = { Order = 1, Color = Color3.fromRGB(170, 200, 220), Label = "Обычный" },
	Rare = { Order = 2, Color = Color3.fromRGB(90, 170, 255), Label = "Редкий" },
	Epic = { Order = 3, Color = Color3.fromRGB(190, 110, 255), Label = "Эпический" },
	Legendary = { Order = 4, Color = Color3.fromRGB(255, 190, 70), Label = "Легендарный" },
}

--[[
	Shape — параметры процедурной 3D-модели (см. shared/Logic/CreatureModel).
	Body: "Puff" (пушистый шар), "Crystal" (гранёный), "Drop" (капля), "Star" (звезда), "Dragon".
	Forms — визуальные формы. Открываются на указанном уровне питомца.
]]
Pets.List = {
	Kreemi = {
		Name = "Крими",
		Rarity = "Epic",
		Description = "Пушистое энергетическое существо. Меняет форму, обожает блестяшки и немного боится темноты.",
		Source = "Story", -- выдаётся за спасение в Crystal Cave
		Stats = { Luck = 10, Sense = 6, Glow = 4 },
		Shape = {
			Body = "Puff",
			Size = 1.6,
			Primary = Color3.fromRGB(150, 225, 255),
			Secondary = Color3.fromRGB(255, 170, 230),
			Glow = Color3.fromRGB(120, 240, 255),
			Ears = true,
			Tail = true,
		},
		Forms = {
			{ Id = "Base", Name = "Облачко", Level = 1 },
			{ Id = "Frost", Name = "Морозная форма", Level = 3, Primary = Color3.fromRGB(210, 245, 255), Glow = Color3.fromRGB(170, 255, 255) },
			{ Id = "Prism", Name = "Призма", Level = 6, Primary = Color3.fromRGB(200, 170, 255), Glow = Color3.fromRGB(255, 120, 255) },
			{ Id = "Star", Name = "Звёздная форма", Level = 10, Primary = Color3.fromRGB(255, 230, 150), Glow = Color3.fromRGB(255, 255, 200) },
		},
	},
	Kristallik = {
		Name = "Кристаллик",
		Rarity = "Rare",
		Description = "Живёт среди светящихся кристаллов. Звенит, когда радуется.",
		Source = "CrystalCave",
		Stats = { Luck = 4, Sense = 10, Glow = 6 },
		Shape = {
			Body = "Crystal",
			Size = 1.4,
			Primary = Color3.fromRGB(120, 200, 255),
			Secondary = Color3.fromRGB(60, 120, 255),
			Glow = Color3.fromRGB(100, 220, 255),
		},
		Forms = {
			{ Id = "Base", Name = "Голубой", Level = 1 },
			{ Id = "Rose", Name = "Розовый кварц", Level = 5, Primary = Color3.fromRGB(255, 160, 210), Glow = Color3.fromRGB(255, 120, 190) },
		},
	},
	Plum = {
		Name = "Плюм",
		Rarity = "Common",
		Description = "Мягкий как сугроб, прыгает по веткам ледяного леса.",
		Source = "IceForest",
		Stats = { Luck = 8, Sense = 2, Glow = 2 },
		Shape = {
			Body = "Drop",
			Size = 1.3,
			Primary = Color3.fromRGB(180, 140, 255),
			Secondary = Color3.fromRGB(255, 255, 255),
			Glow = Color3.fromRGB(200, 160, 255),
			Ears = true,
		},
		Forms = {
			{ Id = "Base", Name = "Сиреневый", Level = 1 },
			{ Id = "Mint", Name = "Мятный", Level = 5, Primary = Color3.fromRGB(150, 255, 210), Glow = Color3.fromRGB(120, 255, 190) },
		},
	},
	Iskrik = {
		Name = "Искрик",
		Rarity = "Rare",
		Description = "Маленькая искорка с озера. Светится ярче, когда рядом друзья.",
		Source = "FrozenLake",
		Stats = { Luck = 3, Sense = 3, Glow = 12 },
		Shape = {
			Body = "Star",
			Size = 1.2,
			Primary = Color3.fromRGB(255, 220, 120),
			Secondary = Color3.fromRGB(255, 150, 60),
			Glow = Color3.fromRGB(255, 230, 140),
		},
		Forms = {
			{ Id = "Base", Name = "Солнечный", Level = 1 },
			{ Id = "Aqua", Name = "Аква", Level = 5, Primary = Color3.fromRGB(120, 255, 240), Glow = Color3.fromRGB(100, 255, 230) },
		},
	},
	Snezhok = {
		Name = "Снежок",
		Rarity = "Common",
		Description = "Круглый, смешной и всегда голодный. Прячется в снежных холмах долины.",
		Source = "FrozenValley",
		Stats = { Luck = 6, Sense = 4, Glow = 1 },
		Shape = {
			Body = "Puff",
			Size = 1.2,
			Primary = Color3.fromRGB(245, 250, 255),
			Secondary = Color3.fromRGB(150, 200, 255),
			Glow = Color3.fromRGB(210, 240, 255),
			Ears = false,
			Tail = false,
		},
		Forms = {
			{ Id = "Base", Name = "Снежный", Level = 1 },
			{ Id = "Berry", Name = "Ягодный", Level = 5, Primary = Color3.fromRGB(255, 190, 200), Glow = Color3.fromRGB(255, 160, 180) },
		},
	},
	Khromik = {
		Name = "Хромик",
		Rarity = "Rare",
		Description = "Сделан Бюро из блестящих деталей. Выдаётся лучшим исследователям.",
		Source = "Achievement", -- достижение "Опытный исследователь"
		Stats = { Luck = 7, Sense = 7, Glow = 3 },
		Shape = {
			Body = "Crystal",
			Size = 1.3,
			Primary = Color3.fromRGB(200, 205, 215),
			Secondary = Color3.fromRGB(120, 130, 150),
			Glow = Color3.fromRGB(140, 255, 200),
			Metal = true,
		},
		Forms = {
			{ Id = "Base", Name = "Хром", Level = 1 },
			{ Id = "Gold", Name = "Золото", Level = 7, Primary = Color3.fromRGB(255, 210, 110), Glow = Color3.fromRGB(255, 240, 160) },
		},
	},
	Frostik = {
		Name = "Фростик",
		Rarity = "Legendary",
		Description = "Детёныш ледяного дракона из секретной пещеры. Его видели единицы.",
		Source = "DragonCave",
		Stats = { Luck = 12, Sense = 12, Glow = 10 },
		Shape = {
			Body = "Dragon",
			Size = 1.7,
			Primary = Color3.fromRGB(140, 220, 255),
			Secondary = Color3.fromRGB(230, 250, 255),
			Glow = Color3.fromRGB(90, 200, 255),
			Tail = true,
		},
		Forms = {
			{ Id = "Base", Name = "Ледяной", Level = 1 },
			{ Id = "Aurora", Name = "Полярное сияние", Level = 8, Primary = Color3.fromRGB(140, 255, 200), Glow = Color3.fromRGB(200, 120, 255) },
		},
	},
}

-- Порядок показа в коллекции
Pets.Order = { "Kreemi", "Snezhok", "Plum", "Kristallik", "Iskrik", "Khromik", "Frostik" }

-- Редкие существа, которых можно только обнаружить (не питомцы) — для галереи
Pets.Discoverables = {
	IceDragon = {
		Name = "Ледяной дракон Борей",
		Rarity = "Legendary",
		Description = "Древний страж ледяной планеты. Спит в секретной пещере и охраняет своих детёнышей.",
	},
}

function Pets.Get(petId: string)
	return Pets.List[petId]
end

-- Форма питомца с учётом цветов по умолчанию
function Pets.ResolveForm(petId: string, formId: string?)
	local def = Pets.List[petId]
	if not def then
		return nil
	end
	local chosen = def.Forms[1]
	for _, form in def.Forms do
		if form.Id == formId then
			chosen = form
			break
		end
	end
	return {
		Id = chosen.Id,
		Name = chosen.Name,
		Level = chosen.Level,
		Primary = chosen.Primary or def.Shape.Primary,
		Secondary = chosen.Secondary or def.Shape.Secondary,
		Glow = chosen.Glow or def.Shape.Glow,
	}
end

return Pets
