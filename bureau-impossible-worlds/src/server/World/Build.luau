--[[
	Build — маленькие помощники для сборки окружения кодом:
	детали, свет, частицы, подсказки взаимодействия, таблички.
	Все миры и лобби собираются через эти функции, поэтому стиль един.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = {}

-- Создаёт деталь. props — любые свойства BasePart (Size, CFrame, Color, Material, ...)
function Build.Part(parent: Instance, props, className: string?): BasePart
	local part = Instance.new(className or "Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		if key ~= "Shape" then
			part[key] = value
		end
	end
	if props.Shape and part:IsA("Part") then
		part.Shape = props.Shape
	end
	part.Parent = parent
	return part
end

function Build.Wedge(parent: Instance, props): BasePart
	-- Готовая 3D-модель из ReplicatedStorage.Assets.Props/<category>/<вариант>.
-- Модели кладутся туда в Studio (Creator Store, без скриптов). Если папки нет —
-- возвращает nil, и вызывающий код строит запасной вариант из деталей.
-- pos — точка на земле (низ модели), height — нужная высота в стадах.
function Build.Prop(parent: Instance, category: string, pos: Vector3, height: number, pick: number?, yaw: number?): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = assets and assets:FindFirstChild("Props")
	local folder = props and props:FindFirstChild(category)
	if not folder then
		return nil
	end
	local list = {}
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			table.insert(list, child)
		end
	end
	if #list == 0 then
		return nil
	end
	local model = list[((pick or 1) - 1) % #list + 1]:Clone()
	local _, size = model:GetBoundingBox()
	if size.Y > 0.05 then
		model:ScaleTo(model:GetScale() * height / size.Y)
	end
	local box, newSize = model:GetBoundingBox()
	local target = CFrame.new(pos + Vector3.new(0, newSize.Y / 2, 0)) * CFrame.Angles(0, yaw or 0, 0)
	model:PivotTo(target * box:ToObjectSpace(model:GetPivot()))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = parent
	return model
end

return Build.Part(parent, props, "WedgePart")
end

function Build.Ball(parent: Instance, position: Vector3, diameter: number, color: Color3, material: Enum.Material, extra)
	local props = { Shape = Enum.PartType.Ball, Size = Vector3.one * diameter, CFrame = CFrame.new(position), Color = color, Material = material }
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	-- Готовая 3D-модель из ReplicatedStorage.Assets.Props/<category>/<вариант>.
-- Модели кладутся туда в Studio (Creator Store, без скриптов). Если папки нет —
-- возвращает nil, и вызывающий код строит запасной вариант из деталей.
-- pos — точка на земле (низ модели), height — нужная высота в стадах.
function Build.Prop(parent: Instance, category: string, pos: Vector3, height: number, pick: number?, yaw: number?): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = assets and assets:FindFirstChild("Props")
	local folder = props and props:FindFirstChild(category)
	if not folder then
		return nil
	end
	local list = {}
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			table.insert(list, child)
		end
	end
	if #list == 0 then
		return nil
	end
	local model = list[((pick or 1) - 1) % #list + 1]:Clone()
	local _, size = model:GetBoundingBox()
	if size.Y > 0.05 then
		model:ScaleTo(model:GetScale() * height / size.Y)
	end
	local box, newSize = model:GetBoundingBox()
	local target = CFrame.new(pos + Vector3.new(0, newSize.Y / 2, 0)) * CFrame.Angles(0, yaw or 0, 0)
	model:PivotTo(target * box:ToObjectSpace(model:GetPivot()))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = parent
	return model
end

return Build.Part(parent, props)
end

-- Цилиндр, стоящий вертикально (в Roblox ось цилиндра — X, поэтому поворачиваем)
function Build.Pillar(parent: Instance, base: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material, extra)
	local props = {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material,
	}
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	-- Готовая 3D-модель из ReplicatedStorage.Assets.Props/<category>/<вариант>.
-- Модели кладутся туда в Studio (Creator Store, без скриптов). Если папки нет —
-- возвращает nil, и вызывающий код строит запасной вариант из деталей.
-- pos — точка на земле (низ модели), height — нужная высота в стадах.
function Build.Prop(parent: Instance, category: string, pos: Vector3, height: number, pick: number?, yaw: number?): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = assets and assets:FindFirstChild("Props")
	local folder = props and props:FindFirstChild(category)
	if not folder then
		return nil
	end
	local list = {}
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			table.insert(list, child)
		end
	end
	if #list == 0 then
		return nil
	end
	local model = list[((pick or 1) - 1) % #list + 1]:Clone()
	local _, size = model:GetBoundingBox()
	if size.Y > 0.05 then
		model:ScaleTo(model:GetScale() * height / size.Y)
	end
	local box, newSize = model:GetBoundingBox()
	local target = CFrame.new(pos + Vector3.new(0, newSize.Y / 2, 0)) * CFrame.Angles(0, yaw or 0, 0)
	model:PivotTo(target * box:ToObjectSpace(model:GetPivot()))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = parent
	return model
end

return Build.Part(parent, props)
end

function Build.Model(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

function Build.Folder(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

function Build.Light(part: BasePart, color: Color3, range: number, brightness: number, shadows: boolean?): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = shadows == true
	light.Parent = part
	return light
end

function Build.Spot(part: BasePart, color: Color3, range: number, brightness: number, angle: number, face: Enum.NormalId): SpotLight
	local light = Instance.new("SpotLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Angle = angle
	light.Face = face
	light.Shadows = true
	light.Parent = part
	return light
end

-- Частицы. kind: "Sparkle" | "Snow" | "Mist" | "Glow"
function Build.Particles(part: BasePart, kind: string, color: Color3, rate: number?): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = kind .. "Particles"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.8
	if kind == "Sparkle" then
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
		emitter.Lifetime = NumberRange.new(0.8, 1.6)
		emitter.Speed = NumberRange.new(1, 3)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rate = rate or 6
	elseif kind == "Snow" then
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.LightEmission = 0.3
		emitter.Size = NumberSequence.new(0.25)
		emitter.Lifetime = NumberRange.new(6, 9)
		emitter.Speed = NumberRange.new(2, 4)
		emitter.Acceleration = Vector3.new(0.6, -1.2, 0.3)
		emitter.SpreadAngle = Vector2.new(20, 20)
		emitter.EmissionDirection = Enum.NormalId.Bottom
		emitter.Rate = rate or 20
	elseif kind == "Mist" then
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.LightEmission = 0.2
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 8) })
		emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.75), NumberSequenceKeypoint.new(1, 1) })
		emitter.Lifetime = NumberRange.new(5, 8)
		emitter.Speed = NumberRange.new(0.5, 1.2)
		emitter.SpreadAngle = Vector2.new(60, 10)
		emitter.Rate = rate or 2
	else -- Glow
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
		emitter.Lifetime = NumberRange.new(1, 2)
		emitter.Speed = NumberRange.new(0.3, 0.8)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rate = rate or 3
	end
	emitter.Parent = part
	return emitter
end

-- Подсказка взаимодействия: сама работает на ПК (E), телефоне (касание) и геймпаде
function Build.Prompt(part: BasePart, actionText: string, objectText: string?, hold: number?, distance: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText or ""
	prompt.HoldDuration = hold or 0
	prompt.MaxActivationDistance = distance or 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

-- Надпись над объектом
function Build.Label(part: BasePart, text: string, color: Color3?, offsetY: number?, size: number?): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromScale(size or 8, (size or 8) / 4)
	gui.StudsOffset = Vector3.new(0, offsetY or 4, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansExtraBold
	label.TextScaled = true
	label.TextColor3 = color or Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.4
	label.TextStrokeColor3 = Color3.fromRGB(20, 30, 60)
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	return gui
end

-- Экран на поверхности (табло, мониторы)
function Build.Screen(part: BasePart, face: Enum.NormalId, title: string, bg: Color3?): (SurfaceGui, Frame)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = bg or Color3.fromRGB(15, 25, 55)
	frame.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(160, 180, 230))
	gradient.Rotation = 90
	gradient.Parent = frame
	local header = Instance.new("TextLabel")
	header.Name = "Title"
	header.Size = UDim2.fromScale(1, 0.16)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.BuilderSansExtraBold
	header.TextScaled = true
	header.TextColor3 = Color3.fromRGB(140, 230, 255)
	header.Text = title
	header.Parent = frame
	local rows = Instance.new("Frame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.Position = UDim2.fromScale(0.06, 0.18)
	rows.Size = UDim2.fromScale(0.88, 0.8)
	rows.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = rows
	gui.Parent = part
	return gui, rows
end

-- Плавно "дышащая" яркость неоновой детали делается на клиенте (AmbientController)
-- по тегу "Pulse"; здесь только помечаем.
function Build.Pulse(part: BasePart, speed: number?)
	part:SetAttribute("PulseSpeed", speed or 1)
	game:GetService("CollectionService"):AddTag(part, "Pulse")
end

-- Медленное вращение/парение (тоже на клиенте, тег "Float")
function Build.Float(instance: Instance, amplitude: number?, spin: number?)
	instance:SetAttribute("FloatAmp", amplitude or 0.6)
	instance:SetAttribute("FloatSpin", spin or 0)
	game:GetService("CollectionService"):AddTag(instance, "Float")
end

-- Готовая 3D-модель из ReplicatedStorage.Assets.Props/<category>/<вариант>.
-- Модели кладутся туда в Studio (Creator Store, без скриптов). Если папки нет —
-- возвращает nil, и вызывающий код строит запасной вариант из деталей.
-- pos — точка на земле (низ модели), height — нужная высота в стадах.
function Build.Prop(parent: Instance, category: string, pos: Vector3, height: number, pick: number?, yaw: number?): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = assets and assets:FindFirstChild("Props")
	local folder = props and props:FindFirstChild(category)
	if not folder then
		return nil
	end
	local list = {}
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			table.insert(list, child)
		end
	end
	if #list == 0 then
		return nil
	end
	local model = list[((pick or 1) - 1) % #list + 1]:Clone()
	local _, size = model:GetBoundingBox()
	if size.Y > 0.05 then
		model:ScaleTo(model:GetScale() * height / size.Y)
	end
	local box, newSize = model:GetBoundingBox()
	local target = CFrame.new(pos + Vector3.new(0, newSize.Y / 2, 0)) * CFrame.Angles(0, yaw or 0, 0)
	model:PivotTo(target * box:ToObjectSpace(model:GetPivot()))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = parent
	return model
end

return Build
