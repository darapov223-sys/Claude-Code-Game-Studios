--[[
	Kit — набор элементов интерфейса в едином стиле Бюро:
	тёмно-синие стеклянные панели, золотые акценты, крупные понятные кнопки.
	Масштаб подстраивается под экран (телефон, планшет, ПК, ТВ/консоль).
	Kit.Device — "Phone" | "Tablet" | "Console" | "Desktop" (по экрану, не меняется).
	Kit.Input() — "Gamepad" | "Touch" | "Keyboard" (меняется на лету, см. Kit.InputChanged).
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ContextActionService = game:GetService("ContextActionService")

local Kit = {}

Kit.Theme = {
	Bg = Color3.fromRGB(18, 24, 52),
	Panel = Color3.fromRGB(30, 40, 82),
	PanelLight = Color3.fromRGB(46, 60, 118),
	Accent = Color3.fromRGB(110, 220, 255),
	Gold = Color3.fromRGB(255, 205, 90),
	Pink = Color3.fromRGB(255, 130, 200),
	Green = Color3.fromRGB(110, 230, 150),
	Red = Color3.fromRGB(255, 100, 110),
	Text = Color3.fromRGB(240, 246, 255),
	Muted = Color3.fromRGB(160, 175, 215),
	Title = Enum.Font.BuilderSansExtraBold,
	Body = Enum.Font.BuilderSansBold,
}
local T = Kit.Theme

Kit.Player = Players.LocalPlayer
Kit.Root = nil -- главный ScreenGui
Kit.Current = nil -- открытое окно
Kit.Sound = nil -- функция проигрывания звука (ставит SoundController)
Kit.IsTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
Kit.IsGamepad = UserInputService.GamepadEnabled

-- Тип устройства: решает раскладку интерфейса
local function detectDevice(): string
	if GuiService:IsTenFootInterface() then
		return "Console"
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		return math.min(vp.X, vp.Y) < 600 and "Phone" or "Tablet"
	end
	return "Desktop"
end
Kit.Device = detectDevice()
-- Компактная раскладка: одна кнопка меню, задание сверху (не под джойстиком)
Kit.Compact = Kit.Device == "Phone"

-- Текущий способ управления (игрок может взять геймпад в любой момент)
function Kit.Input(): string
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Gamepad then
		return "Gamepad"
	elseif preferred == Enum.PreferredInput.Touch then
		return "Touch"
	end
	return "Keyboard"
end
local inputChanged = Instance.new("BindableEvent")
Kit.InputChanged = inputChanged.Event
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	Kit.IsGamepad = Kit.Input() == "Gamepad"
	inputChanged:Fire(Kit.Input())
end)
Kit.IsGamepad = Kit.Input() == "Gamepad"

-- Выделяет кнопку для управления геймпадом (только если играют на геймпаде)
function Kit.Focus(object: GuiObject?)
	if Kit.Input() == "Gamepad" and object and object.Visible then
		GuiService.SelectedObject = object
	end
end

-- Картинка кнопки геймпада (сама показывает значки PlayStation или Xbox)
function Kit.GamepadGlyph(parent, keyCode: Enum.KeyCode, size: number, props)
	local glyph = Instance.new("ImageLabel")
	glyph.Name = "GamepadGlyph"
	glyph.BackgroundTransparency = 1
	glyph.Size = UDim2.fromOffset(size, size)
	glyph.Image = UserInputService:GetImageForKeyCode(keyCode)
	if props then
		for k, v in props do
			glyph[k] = v
		end
	end
	glyph.Parent = parent
	return glyph
end

function Kit.Make(className: string, parent: Instance?, props)
	local obj = Instance.new(className)
	if props then
		for k, v in props do
			obj[k] = v
		end
	end
	if parent then
		obj.Parent = parent
	end
	return obj
end

function Kit.Corner(parent, radius: number?)
	return Kit.Make("UICorner", parent, { CornerRadius = UDim.new(0, radius or 14) })
end

function Kit.Stroke(parent, color: Color3?, thickness: number?, transparency: number?)
	return Kit.Make("UIStroke", parent, {
		Color = color or T.Accent,
		Thickness = thickness or 2,
		Transparency = transparency or 0.4,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Kit.Gradient(parent, a: Color3, b: Color3, rotation: number?)
	return Kit.Make("UIGradient", parent, { Color = ColorSequence.new(a, b), Rotation = rotation or 90 })
end

function Kit.Padding(parent, px: number)
	return Kit.Make("UIPadding", parent, {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
	})
end

function Kit.List(parent, padding: number?, horizontal: boolean?, align: Enum.HorizontalAlignment?)
	return Kit.Make("UIListLayout", parent, {
		Padding = UDim.new(0, padding or 8),
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		VerticalAlignment = horizontal and Enum.VerticalAlignment.Center or Enum.VerticalAlignment.Top,
	})
end

function Kit.Grid(parent, cell: Vector2, padding: number?)
	return Kit.Make("UIGridLayout", parent, {
		CellSize = UDim2.fromOffset(cell.X, cell.Y),
		CellPadding = UDim2.fromOffset(padding or 10, padding or 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	})
end

function Kit.Panel(parent, props)
	local frame = Kit.Make("Frame", parent, {
		BackgroundColor3 = T.Panel,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
	})
	if props then
		for k, v in props do
			frame[k] = v
		end
	end
	Kit.Corner(frame, 16)
	Kit.Stroke(frame, T.Accent, 2, 0.55)
	Kit.Gradient(frame, Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 195, 235), 90)
	return frame
end

function Kit.Text(parent, text: string, size: number, props)
	local label = Kit.Make("TextLabel", parent, {
		BackgroundTransparency = 1,
		Text = text,
		Font = T.Body,
		TextSize = size,
		TextColor3 = T.Text,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, size + 6),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	if props then
		for k, v in props do
			label[k] = v
		end
	end
	return label
end

function Kit.Play(name: string)
	if Kit.Sound then
		Kit.Sound(name)
	end
end

-- Кнопка с анимацией нажатия. Работает мышью, касанием и геймпадом.
function Kit.Button(parent, text: string, color: Color3?, onClick, props)
	local base = color or T.Accent
	local button = Kit.Make("TextButton", parent, {
		Text = text,
		Font = T.Title,
		TextSize = 20,
		TextColor3 = Color3.fromRGB(15, 20, 45),
		BackgroundColor3 = base,
		AutoButtonColor = false,
		Size = UDim2.fromOffset(160, 48),
		Selectable = true,
	})
	if props then
		for k, v in props do
			button[k] = v
		end
	end
	Kit.Corner(button, 12)
	Kit.Gradient(button, Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 210, 230), 90)
	local scale = Kit.Make("UIScale", button, { Scale = 1 })
	button.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.05 }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
	button.Activated:Connect(function()
		scale.Scale = 0.92
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		Kit.Play("Click")
		if onClick then
			onClick()
		end
	end)
	return button
end

-- Иконка-эмодзи в кружке (не нужны загруженные картинки)
function Kit.Icon(parent, emoji: string, size: number, bg: Color3?)
	local holder = Kit.Make("Frame", parent, {
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = bg or T.PanelLight,
	})
	Kit.Corner(holder, size)
	Kit.Make("TextLabel", holder, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = emoji,
		TextScaled = true,
		Font = T.Body,
		TextColor3 = T.Text,
	})
	return holder
end

function Kit.ProgressBar(parent, fraction: number, color: Color3?, height: number?)
	local bar = Kit.Make("Frame", parent, {
		Size = UDim2.new(1, 0, 0, height or 12),
		BackgroundColor3 = Color3.fromRGB(12, 16, 36),
	})
	Kit.Corner(bar, 8)
	local fill = Kit.Make("Frame", bar, {
		Name = "Fill",
		Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1),
		BackgroundColor3 = color or T.Accent,
	})
	Kit.Corner(fill, 8)
	Kit.Gradient(fill, Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 200, 220), 90)
	return bar, fill
end

-- Корневой ScreenGui с адаптивным масштабом
function Kit.Init()
	local playerGui = Kit.Player:WaitForChild("PlayerGui")
	local root = Kit.Make("ScreenGui", playerGui, {
		Name = "BureauUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- не залезать под чёлку телефона и верхнюю панель Roblox, на ТВ — в безопасную зону
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	})
	Kit.Root = root
	local uiScale = Kit.Make("UIScale", root, { Scale = 1 })
	Kit.RootScale = uiScale
	local function rescale()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local vp = camera.ViewportSize
		local s = math.min(vp.X / 1280, vp.Y / 760)
		if Kit.Device == "Phone" then
			-- на телефоне интерфейс компактный: игре нужен экран, а пальцам — джойстик и прыжок
			s = math.clamp(vp.Y / 620, 0.5, 0.75) -- кнопки не меньше ~44pt под палец
		elseif Kit.Device == "Tablet" then
			s = math.clamp(s, 0.6, 1)
		elseif Kit.Device == "Console" then
			s = math.clamp(s, 0.9, 1.15) -- телевизор далеко: чуть крупнее, но не на весь экран
		else
			s = math.clamp(s, 0.6, 1.25)
		end
		uiScale.Scale = s
		if Kit.Current then
			Kit.Current.Scale.Scale = Kit.FitScale(Kit.Current)
		end
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	return root
end

--[[
	Окно (модальная панель) с заголовком, кнопкой закрытия и прокруткой.
	render(content) вызывается при каждом открытии и при Kit.Refresh().
]]
local windows = {}

function Kit.Window(id: string, title: string, icon: string, render, size: Vector2?)
	local s = size or Vector2.new(760, 520)
	local frame = Kit.Panel(Kit.Root, {
		Name = "Window_" .. id,
		Size = UDim2.fromOffset(s.X, s.Y),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Visible = false,
		ZIndex = 5,
	})
	local scale = Kit.Make("UIScale", frame, { Scale = 1 })
	local header = Kit.Make("Frame", frame, { Size = UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1 })
	Kit.Icon(header, icon, 44, T.Bg).Position = UDim2.fromOffset(16, 10)
	Kit.Text(header, title, 30, { Font = T.Title, Position = UDim2.fromOffset(72, 14), Size = UDim2.new(1, -150, 0, 36) })
	local close = Kit.Button(header, "✕", T.Red, function()
		Kit.Close()
	end, { Size = UDim2.fromOffset(48, 48), Position = UDim2.new(1, -62, 0, 8), TextSize = 24 })
	local content = Kit.Make("ScrollingFrame", frame, {
		Name = "Content",
		Position = UDim2.fromOffset(16, 72),
		Size = UDim2.new(1, -32, 1, -88),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = T.Accent,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	local window = { Id = id, Frame = frame, Content = content, Render = render, Scale = scale, Close = close, BaseSize = s }
	windows[id] = window
	return window
end

function Kit.Clear(container: Instance)
	for _, child in container:GetChildren() do
		if not child:IsA("UIBase") or child:IsA("UIGridStyleLayout") then
			child:Destroy()
		end
	end
end

function Kit.Refresh(id: string?)
	local window = id and windows[id] or Kit.Current
	if window and window.Frame.Visible then
		for _, child in window.Content:GetChildren() do
			child:Destroy()
		end
		window.Render(window.Content)
	end
end

-- Во сколько уменьшить окно, чтобы оно не закрывало весь экран
function Kit.FitScale(window): number
	local rootScale = Kit.RootScale and Kit.RootScale.Scale or 1
	local abs = Kit.Root.AbsoluteSize
	local share = Kit.Compact and Vector2.new(0.78, 0.82) or Vector2.new(0.8, 0.84)
	local fx = abs.X * share.X / (window.BaseSize.X * rootScale)
	local fy = abs.Y * share.Y / (window.BaseSize.Y * rootScale)
	return math.clamp(math.min(1, fx, fy), 0.4, 1)
end

-- Кнопка B / Круг на геймпаде закрывает окно
local function bindBack(on: boolean)
	if on then
		ContextActionService:BindActionAtPriority("BureauCloseWindow", function(_, state)
			if state == Enum.UserInputState.Begin and Kit.Current then
				Kit.Close()
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	else
		ContextActionService:UnbindAction("BureauCloseWindow")
	end
end

function Kit.Open(id: string)
	local window = windows[id]
	if not window then
		return
	end
	if Kit.Current and Kit.Current ~= window then
		Kit.Current.Frame.Visible = false
	end
	Kit.Current = window
	window.Frame.Visible = true
	local fit = Kit.FitScale(window)
	window.Scale.Scale = fit * 0.85
	TweenService:Create(window.Scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = fit }):Play()
	Kit.Refresh(id)
	Kit.Play("Click")
	bindBack(true)
	if Kit.Input() == "Gamepad" then
		-- сразу на первую кнопку внутри окна, а не на крестик
		local first
		for _, d in window.Content:GetDescendants() do
			if d:IsA("GuiButton") and d.Selectable and d.Visible then
				first = d
				break
			end
		end
		Kit.Focus(first or window.Close)
	end
end

function Kit.Close()
	if Kit.Current then
		Kit.Current.Frame.Visible = false
		Kit.Current = nil
	end
	bindBack(false)
	GuiService.SelectedObject = nil
end

function Kit.IsOpen(id: string): boolean
	return Kit.Current ~= nil and Kit.Current.Id == id
end

function Kit.Toggle(id: string)
	if Kit.IsOpen(id) then
		Kit.Close()
	else
		Kit.Open(id)
	end
end

-- Карточка (для предметов, существ, заданий)
function Kit.Card(parent, props)
	local card = Kit.Make("Frame", parent, {
		BackgroundColor3 = T.PanelLight,
		BackgroundTransparency = 0.1,
		Size = UDim2.new(1, -10, 0, 90),
	})
	if props then
		for k, v in props do
			card[k] = v
		end
	end
	Kit.Corner(card, 12)
	Kit.Stroke(card, T.Accent, 1.5, 0.7)
	return card
end

function Kit.FormatNumber(n: number): string
	if n >= 1000000 then
		return string.format("%.1fM", n / 1000000)
	elseif n >= 10000 then
		return string.format("%.1fK", n / 1000)
	end
	return tostring(math.floor(n))
end

return Kit
