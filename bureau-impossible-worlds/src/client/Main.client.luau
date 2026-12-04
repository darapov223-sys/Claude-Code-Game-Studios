--[[
	Точка входа клиента. Запускает все контроллеры по порядку.
	Порядок важен: Kit создаёт корневой интерфейс, State принимает данные
	с сервера, остальные контроллеры подписываются на изменения.
]]

local Client = script.Parent
local Controllers = Client:WaitForChild("Controllers")
local UI = Client:WaitForChild("UI")

local Kit = require(UI.Kit)
local Hud = require(UI.Hud)
local Menus = require(UI.Menus)
local State = require(Controllers.State)
local SoundController = require(Controllers.SoundController)
local NotifyController = require(Controllers.NotifyController)
local EffectsController = require(Controllers.EffectsController)
local AmbientController = require(Controllers.AmbientController)
local PetController = require(Controllers.PetController)
local ToolController = require(Controllers.ToolController)
local PromptController = require(Controllers.PromptController)
local IntroController = require(Controllers.IntroController)

local function step(name: string, fn)
	local ok, err = pcall(fn)
	if not ok then
		warn("[Бюро] Ошибка запуска " .. name .. ": " .. tostring(err))
	end
end

step("Kit", Kit.Init)
step("State", State.Init)
step("Sound", SoundController.Init)
step("Notify", NotifyController.Init)
step("Effects", EffectsController.Init)
step("Ambient", AmbientController.Init)
step("Pets", PetController.Init)
step("Tools", ToolController.Init)
step("Menus", Menus.Init)
step("Hud", function()
	Hud.Init(function(id: string)
		Kit.Toggle(id)
	end)
end)
step("Prompts", PromptController.Init)
Menus.ReplayIntro = IntroController.Replay
step("Intro", IntroController.Init)
