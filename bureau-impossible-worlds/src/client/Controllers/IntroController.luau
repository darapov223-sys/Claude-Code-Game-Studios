--[[
	IntroController — главное меню и вступительный ролик.
	  * При входе показывает экран "Бюро: Невозможные миры" с кнопкой "Играть".
	  * Новичку после "Играть" показывается короткий ролик: доктор Нора,
	    холодильник светится и трясётся, силуэт Крими убегает внутрь.
	  * Ролик можно пропустить. Повтор — кнопка в Настройках.
	  * В экспедиции (на сервере экспедиции) меню не показывается.
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Pets = require(Shared.Config.Pets)
local CreatureModel = require(Shared.Logic.CreatureModel)
local State = require(script.Parent.State)
local EffectsController = require(script.Parent.EffectsController)
local Kit = require(script.Parent.Parent.UI.Kit)
local Hud = require(script.Parent.Parent.UI.Hud)

local IntroController = {}
local T = Kit.Theme
local localPlayer = Players.LocalPlayer
local playing = false
local skipRequested = false

local NORA_LINES = {
	"Привет! Я доктор Нора, руководитель Бюро невозможных находок.",
	"Мы изучаем места, которые не должны существовать. Например… наш холодильник.",
	"Смотри! Он снова светится!",
}
local AFTER_LINES = {
	"Ты видел? Внутрь убежало маленькое существо!",
	"Похоже, это Крими — он боится темноты и может потеряться во льдах.",
	"Подойди к терминалу экспедиций рядом с холодильником. Найди Крими!",
}

local function findFridge(): Model?
	local list = CollectionService:GetTagged("Fridge")
	return list[1]
end

-- Ждём, пока диалог закончится или игрок нажмёт "Пропустить"
local function dialogAndWait(lines: { string })
	local done = false
	Hud.Dialog("Доктор Нора", lines, function()
		done = true
	end)
	while not done and not skipRequested do
		task.wait(0.1)
	end
end

local function waitOrSkip(seconds: number)
	local t = 0
	while t < seconds and not skipRequested do
		t += task.wait(0.05)
	end
end

local function playCinematic(markDone: boolean)
	if playing then
		return
	end
	playing = true
	skipRequested = false
	local camera = workspace.CurrentCamera
	local fridge = findFridge()
	local function skip()
		skipRequested = true
		if Hud.Advance then
			-- закрываем текущие реплики
			for _ = 1, 10 do
				Hud.Advance()
			end
		end
	end
	-- На геймпаде пропуск — кнопкой B / Круг
	ContextActionService:BindActionAtPriority("BureauSkipIntro", function(_, state)
		if state == Enum.UserInputState.Begin then
			skip()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	local skipButton = Kit.Button(Kit.Root, "Пропустить ⏭", T.PanelLight, skip, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -20), Size = UDim2.fromOffset(200, 50), TextColor3 = T.Text, ZIndex = 40 })
	-- На сенсорном экране справа внизу кнопка прыжка: переносим "Пропустить" наверх
	if Kit.Input() == "Touch" then
		skipButton.AnchorPoint = Vector2.new(1, 0)
		skipButton.Position = UDim2.new(1, -12, 0, 64)
	end

	local glow, kreemi, follow
	if fridge then
		-- Основание холодильника: корпус Body стоит на 15.1 стада выше пола,
		-- дверь смотрит в сторону +Z (к спавну лобби)
		local body = fridge:FindFirstChild("Body")
		local floor = body and (body.CFrame * CFrame.new(0, -15.1, 0)) or fridge:GetPivot()
		local front = floor * CFrame.new(0, 0, 6.5)
		local focus = floor.Position + Vector3.new(0, 13, 0)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt((floor * CFrame.new(36, 11, 44)).Position, focus)
		TweenService:Create(camera, TweenInfo.new(6, Enum.EasingStyle.Sine), {
			CFrame = CFrame.lookAt((floor * CFrame.new(24, 7, 26)).Position, focus - Vector3.new(0, 2, 0)),
		}):Play()
		glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(120, 240, 255)
		glow.Range = 30
		glow.Brightness = 0
		glow.Parent = body or fridge:FindFirstChildWhichIsA("BasePart")

		dialogAndWait({ NORA_LINES[1], NORA_LINES[2] })
		if not skipRequested then
			Kit.Play("Crystal")
			TweenService:Create(glow, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), { Brightness = 6 }):Play()
			EffectsController.Shake(0.8, 1.6)
			Hud.Dialog("Доктор Нора", { NORA_LINES[3] })
			waitOrSkip(1.2)
		end
		if not skipRequested then
			-- Силуэт Крими пробегает мимо и прыгает в холодильник
			local def = Pets.Get("Kreemi")
			local dark = { Primary = Color3.fromRGB(25, 30, 55), Secondary = Color3.fromRGB(25, 30, 55), Glow = Color3.fromRGB(120, 240, 255) }
			local ok, model = pcall(CreatureModel.Build, "Kreemi", def, dark, 1)
			if ok and model then
				kreemi = model
				local startCf = front * CFrame.new(-16, 2, 14)
				local endCf = front * CFrame.new(0, 3, -1)
				kreemi:PivotTo(startCf)
				kreemi.Parent = workspace
				local t0 = os.clock()
				follow = RunService.RenderStepped:Connect(function()
					local a = math.clamp((os.clock() - t0) / 1.6, 0, 1)
					local hop = math.abs(math.sin(a * math.pi * 4)) * 2
					local cf = startCf:Lerp(endCf, a) * CFrame.new(0, hop, 0)
					kreemi:PivotTo(cf)
					local s = 1 - math.max(0, a - 0.8) * 5
					for _, d in kreemi:GetDescendants() do
						if d:IsA("BasePart") and d.Name ~= "Root" then
							d.LocalTransparencyModifier = 1 - math.max(s, 0)
						end
					end
				end)
				Kit.Play("PetSurprised")
				waitOrSkip(1.8)
			end
			EffectsController.Shake(1.2, 0.8)
			waitOrSkip(0.6)
		end
		if follow then
			follow:Disconnect()
		end
		if kreemi then
			kreemi:Destroy()
		end
		if glow then
			glow:Destroy()
		end
		if not skipRequested then
			dialogAndWait(AFTER_LINES)
		end
	end
	camera.CameraType = Enum.CameraType.Custom
	local humanoid = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	skipButton:Destroy()
	ContextActionService:UnbindAction("BureauSkipIntro")
	if skipRequested then
		Hud.Dialog("Доктор Нора", { AFTER_LINES[3] })
	end
	if markDone then
		Net.Get("IntroFinished"):FireServer()
	end
	playing = false
end

local function showMainMenu(onPlay)
	local overlay = Kit.Make("Frame", Kit.Root, {
		Name = "MainMenu",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = T.Bg,
		BackgroundTransparency = 0.15,
		ZIndex = 50,
	})
	Kit.Gradient(overlay, Color3.fromRGB(40, 70, 140), Color3.fromRGB(10, 14, 36), 90)
	Kit.Text(overlay, "🧊 БЮРО", 72, {
		Font = T.Title,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromOffset(700, 90),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = T.Accent,
		ZIndex = 51,
	})
	Kit.Text(overlay, "НЕВОЗМОЖНЫЕ МИРЫ", 40, {
		Font = T.Title,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.41),
		Size = UDim2.fromOffset(700, 50),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 51,
	})
	Kit.Text(overlay, "Исследуй миры внутри обычных вещей и спасай удивительных существ", 20, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(700, 30),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = T.Muted,
		ZIndex = 51,
	})
	local play = Kit.Button(overlay, "▶ Играть", T.Green, function()
		overlay:Destroy()
		onPlay()
	end, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.65), Size = UDim2.fromOffset(300, 74), TextSize = 34, ZIndex = 52 })
	local pulse = TweenService:Create(play, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Size = UDim2.fromOffset(320, 80) })
	pulse:Play()
	play.Destroying:Connect(function()
		pulse:Cancel()
	end)
	Kit.Focus(play) -- на геймпаде «Играть» сразу выбрана: жми A / Крестик
end

function IntroController.Replay()
	task.spawn(playCinematic, false)
end

function IntroController.Init()
	task.spawn(function()
		local data = State.WaitForData()
		local worlds = workspace:WaitForChild("Worlds", 10)
		if State.Expedition or (worlds and worlds:GetAttribute("IsExpeditionServer") == true) then
			return
		end
		task.wait(0.3)
		if State.Expedition then
			return
		end
		showMainMenu(function()
			Kit.Play("Click")
			if not data.IntroDone then
				task.spawn(playCinematic, true)
			end
		end)
	end)
end

return IntroController
