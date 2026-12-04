--[[
	PromptController — открывает окна интерфейса, когда игрок активирует
	ProximityPrompt с атрибутом OpenUI (терминал, магазин, мастерская,
	галерея, доска заданий, база). Работает одинаково на ПК, телефоне
	и геймпаде — ProximityPrompt сам показывает нужную кнопку.
]]

local ProximityPromptService = game:GetService("ProximityPromptService")

local Kit = require(script.Parent.Parent.UI.Kit)

local PromptController = {}

local WINDOWS = {
	Expedition = "Expedition",
	Shop = "Shop",
	Upgrades = "Upgrades",
	Collection = "Collection",
	Quests = "Quests",
	Base = "Base",
}

function PromptController.Init()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local target = prompt:GetAttribute("OpenUI")
		local window = target and WINDOWS[target]
		if window then
			Kit.Open(window)
		end
	end)
end

return PromptController
