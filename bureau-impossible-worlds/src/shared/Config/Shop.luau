--[[
	Shop — товары за игровую валюту. Только косметика: никаких
	преимуществ за деньги. Робуксы — через GameConfig.Monetization.

	Kind:
	  Trail      — светящийся след за персонажем
	  PetSkin    — дополнительная форма питомца (Pet + Form)
	  Decor      — украшение личной базы
	  Emote      — эмоция (анимация + эффект над головой)
]]

local Shop = {}

Shop.Items = {
	Trail_Snow = { Kind = "Trail", Name = "Снежный след", Price = { Coins = 250 }, Color = Color3.fromRGB(230, 245, 255) },
	Trail_Crystal = { Kind = "Trail", Name = "Кристальный след", Price = { Coins = 600 }, Color = Color3.fromRGB(110, 210, 255), RequiredLevel = 3 },
	Trail_Aurora = { Kind = "Trail", Name = "След полярного сияния", Price = { Crystals = 15 }, Color = Color3.fromRGB(150, 255, 200), RequiredLevel = 8 },
	Trail_Gold = { Kind = "Trail", Name = "Золотой след", Price = nil, Color = Color3.fromRGB(255, 210, 90), GamePass = "Supporter" },

	Skin_KreemiNight = { Kind = "PetSkin", Name = "Крими: Ночное небо", Pet = "Kreemi", Price = { Coins = 900 }, Primary = Color3.fromRGB(70, 80, 170), Glow = Color3.fromRGB(190, 160, 255), RequiredLevel = 4 },
	Skin_KreemiCandy = { Kind = "PetSkin", Name = "Крими: Леденец", Pet = "Kreemi", Price = { Coins = 900 }, Primary = Color3.fromRGB(255, 160, 200), Glow = Color3.fromRGB(255, 220, 240), RequiredLevel = 4 },

	Decor_IceLamp = { Kind = "Decor", Name = "Ледяная лампа", Price = { Coins = 150 }, Color = Color3.fromRGB(170, 230, 255) },
	Decor_CrystalPlant = { Kind = "Decor", Name = "Кристальное растение", Price = { Coins = 300 }, Color = Color3.fromRGB(120, 220, 255) },
	Decor_SnowGlobe = { Kind = "Decor", Name = "Снежный шар", Price = { Coins = 450 }, Color = Color3.fromRGB(240, 250, 255), RequiredLevel = 5 },
	Decor_Rug = { Kind = "Decor", Name = "Ковёр Бюро", Price = { Coins = 200 }, Color = Color3.fromRGB(70, 90, 160) },
	Decor_Telescope = { Kind = "Decor", Name = "Телескоп аномалий", Price = { Coins = 700, Crystals = 3 }, Color = Color3.fromRGB(180, 150, 110), RequiredLevel = 6 },
	Decor_Fountain = { Kind = "Decor", Name = "Фонтан из льда", Price = { Coins = 1200, Crystals = 5 }, Color = Color3.fromRGB(150, 220, 255), RequiredLevel = 10 },

	Emote_Wave = { Kind = "Emote", Name = "Привет!", Price = nil, Icon = "👋" }, -- есть у всех
	Emote_Dance = { Kind = "Emote", Name = "Танец снежинки", Price = { Coins = 300 }, Icon = "💃" },
	Emote_Cheer = { Kind = "Emote", Name = "Ура!", Price = { Coins = 200 }, Icon = "🎉" },
	Emote_Snowball = { Kind = "Emote", Name = "Снежок", Price = { Coins = 400 }, Icon = "☃️", RequiredLevel = 3 },
}

Shop.Order = {
	"Trail_Snow", "Trail_Crystal", "Trail_Aurora", "Trail_Gold",
	"Skin_KreemiNight", "Skin_KreemiCandy",
	"Decor_IceLamp", "Decor_Rug", "Decor_CrystalPlant", "Decor_SnowGlobe", "Decor_Telescope", "Decor_Fountain",
	"Emote_Wave", "Emote_Cheer", "Emote_Dance", "Emote_Snowball",
}

-- Бесплатные стартовые вещи
Shop.Starter = { "Emote_Wave" }

-- Слоты для украшений на личной базе
Shop.BaseDecorSlots = 6

return Shop
