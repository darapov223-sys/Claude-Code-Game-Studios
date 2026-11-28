--[[
	Items — ресурсы и предметы инвентаря.
	Coins/Crystals — валюты и хранятся отдельно (не в инвентаре).
]]

local Items = {}

Items.Currencies = {
	Coins = { Name = "Монеты исследователя", Short = "Монеты", Color = Color3.fromRGB(255, 210, 90) },
	Crystals = { Name = "Кристаллы энергии", Short = "Кристаллы энергии", Color = Color3.fromRGB(120, 230, 255) },
}

-- Ресурсы, которые собираются в мире
Items.List = {
	SnowShard = {
		Name = "Снежный осколок",
		Description = "Холодный, звенящий осколок из Frozen Valley.",
		Category = "Resource",
		SellCoins = 3,
		Color = Color3.fromRGB(220, 240, 255),
	},
	GlowCrystal = {
		Name = "Светящийся кристалл",
		Description = "Растёт в Crystal Cave. Внутри мерцает энергия.",
		Category = "Resource",
		SellCoins = 8,
		Color = Color3.fromRGB(120, 210, 255),
	},
	FrostBloom = {
		Name = "Морозоцвет",
		Description = "Светящийся цветок ледяного леса.",
		Category = "Resource",
		SellCoins = 6,
		Color = Color3.fromRGB(190, 150, 255),
	},
	IceBerry = {
		Name = "Ледяная ягода",
		Description = "Любимое лакомство существ. Нужна для прокачки питомцев.",
		Category = "Treat",
		SellCoins = 0,
		Color = Color3.fromRGB(255, 120, 170),
	},
	LakeRelic = {
		Name = "Реликвия озера",
		Description = "Древний предмет, вмёрзший в лёд Frozen Lake.",
		Category = "Relic",
		SellCoins = 25,
		Color = Color3.fromRGB(255, 220, 150),
	},
	DragonRune = {
		Name = "Руна дракона",
		Description = "Одна из трёх рун, которые открывают путь в секретную пещеру.",
		Category = "Key",
		SellCoins = 0,
		Color = Color3.fromRGB(110, 200, 255),
	},
	AnomalySample = {
		Name = "Образец аномалии",
		Description = "Собран сканером. Бюро щедро платит за такие находки.",
		Category = "Resource",
		SellCoins = 12,
		Color = Color3.fromRGB(160, 255, 200),
	},
}

Items.Order = { "SnowShard", "GlowCrystal", "FrostBloom", "IceBerry", "LakeRelic", "AnomalySample", "DragonRune" }

function Items.Get(itemId: string)
	return Items.List[itemId]
end

return Items
