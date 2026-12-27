--[[
  Blox Fruits — Menu Externo (Luau)
  Tema: roxo. Abas: Principal, Farm, Jogador, Frutas, Combate, Visuais, Diversos.
  Arrastável em PC (mouse) e mobile (toque). Minimizar/restaurar. Atalho RightControl.
  Executar com qualquer executor de Lua/Luau compatível com Roblox.
--]]

--// Serviços
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")

-- Aguarda o LocalPlayer existir (executores podem rodar antes dele estar pronto)
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait()
    LocalPlayer = Players.LocalPlayer
end

-- Debug: confirma que o script iniciou
print("[Blox Fruits Menu] script iniciado, LocalPlayer =", LocalPlayer.Name)

-- Resolve o pai da UI de forma robusta: muitos executores exigem CoreGui
-- (PlayerGui é destruído em reset de personagem; CoreGui persiste).
local GuiParent = nil
-- Tenta PlayerGui primeiro (mais compatível com executores), fallback CoreGui
local okPg = pcall(function()
    GuiParent = LocalPlayer:WaitForChild("PlayerGui", 10)
end)
if not okPg or not GuiParent then
    pcall(function() GuiParent = game:GetService("CoreGui") end)
end
if not GuiParent then
    GuiParent = LocalPlayer:WaitForChild("PlayerGui")
end

--// Configuração visual (tema roxo)
local Theme = {
    Background = Color3.fromRGB(25, 20, 35),
    Surface = Color3.fromRGB(35, 28, 50),
    SurfaceHover = Color3.fromRGB(45, 36, 65),
    Accent = Color3.fromRGB(160, 80, 255),
    AccentDark = Color3.fromRGB(120, 50, 200),
    Text = Color3.fromRGB(235, 230, 245),
    TextDim = Color3.fromRGB(160, 150, 180),
    Border = Color3.fromRGB(70, 50, 110),
    Success = Color3.fromRGB(80, 220, 120),
    Warning = Color3.fromRGB(240, 180, 60),
    Danger = Color3.fromRGB(230, 70, 90),
}

--// Estado do menu
local State = {
    Enabled = true,
    Minimized = false,
    Dragging = false,
    DragInput = nil,
    DragStart = nil,
    StartPos = nil,
}

--// Utilitários de tween
local function tween(obj, props, duration, style, dir)
    duration = duration or 0.25
    style = style or Enum.EasingStyle.Quad
    dir = dir or Enum.EasingDirection.Out
    local info = TweenInfo.new(duration, style, dir)
    local t = TweenService:Create(obj, info, props)
    t:Play()
    return t
end

--// Notificações (fila simples)
local NotifQueue = {}
local NotifActive = false

local function notify(text, color, duration)
    duration = duration or 3
    color = color or Theme.Text
    table.insert(NotifQueue, {Text = text, Color = color, Duration = duration})
    if not NotifActive then
        task.spawn(function()
            NotifActive = true
            while #NotifQueue > 0 do
                local data = table.remove(NotifQueue, 1)
                local notif = Instance.new("Frame")
                notif.Name = "Notification"
                notif.Size = UDim2.new(0, 280, 0, 52)
                notif.Position = UDim2.new(1, 10, 1, -70)
                notif.BackgroundColor3 = Theme.Background
                notif.BorderSizePixel = 0
                notif.Parent = ScreenGui

                local corner = Instance.new("UICorner")
                corner.CornerRadius = UDim.new(0, 10)
                corner.Parent = notif

                local stroke = Instance.new("UIStroke")
                stroke.Color = data.Color
                stroke.Thickness = 1.5
                stroke.Parent = notif

                local label = Instance.new("TextLabel")
                label.Size = UDim2.new(1, -20, 1, 0)
                label.Position = UDim2.new(0, 10, 0, 0)
                label.BackgroundTransparency = 1
                label.Text = data.Text
                label.TextColor3 = data.Color
                label.TextSize = 14
                label.Font = Enum.Font.Gotham
                label.TextWrapped = true
                label.TextXAlignment = Enum.TextXAlignment.Left
                label.Parent = notif

                tween(notif, {Position = UDim2.new(1, -290, 1, -70)}, 0.3)
                task.wait(data.Duration)
                tween(notif, {Position = UDim2.new(1, 10, 1, -70), BackgroundTransparency = 1}, 0.3)
                task.wait(0.3)
                notif:Destroy()
            end
            NotifActive = false
        end)
    end
end

--// Criação da interface
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BloxFruitsMenu"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = GuiParent
print("[Blox Fruits Menu] ScreenGui pai setado:", GuiParent:GetFullName())

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.new(0, 560, 0, 400)
Main.Position = UDim2.new(0.5, -280, 0.5, -200)
Main.BackgroundColor3 = Theme.Background
Main.BorderSizePixel = 0
Main.ClipsDescendants = true
Main.Active = true
Main.Visible = true
Main.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 14)
MainCorner.Parent = Main

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Theme.Border
MainStroke.Thickness = 1.5
MainStroke.Parent = Main

-- Título / barra superior
local TitleBar = Instance.new("Frame")
TitleBar.Name = "TitleBar"
TitleBar.Size = UDim2.new(1, 0, 0, 44)
TitleBar.BackgroundColor3 = Theme.Surface
TitleBar.BorderSizePixel = 0
TitleBar.Parent = Main

local TitleCorner = Instance.new("UICorner")
TitleCorner.CornerRadius = UDim.new(0, 14)
TitleCorner.Parent = TitleBar

local TitleBarFill = Instance.new("Frame")
TitleBarFill.Name = "Fill"
TitleBarFill.Size = UDim2.new(1, 0, 0.5, 0)
TitleBarFill.Position = UDim2.new(0, 0, 0.5, 0)
TitleBarFill.BackgroundColor3 = Theme.Surface
TitleBarFill.BorderSizePixel = 0
TitleBarFill.Parent = TitleBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Name = "Title"
TitleLabel.Size = UDim2.new(1, -120, 1, 0)
TitleLabel.Position = UDim2.new(0, 16, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "Blox Fruits"
TitleLabel.TextColor3 = Theme.Text
TitleLabel.TextSize = 20
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TitleBar

local SubTitleLabel = Instance.new("TextLabel")
SubTitleLabel.Name = "SubTitle"
SubTitleLabel.Size = UDim2.new(1, -120, 0, 16)
SubTitleLabel.Position = UDim2.new(0, 16, 1, -16)
SubTitleLabel.BackgroundTransparency = 1
SubTitleLabel.Text = "Menu externo • tema roxo • " .. os.date("%H:%M")
SubTitleLabel.TextColor3 = Theme.TextDim
SubTitleLabel.TextSize = 12
SubTitleLabel.Font = Enum.Font.Gotham
SubTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
SubTitleLabel.Parent = TitleBar

-- Container de botões da barra superior (direita)
local BarButtons = Instance.new("Frame")
BarButtons.Name = "BarButtons"
BarButtons.Size = UDim2.new(0, 110, 1, 0)
BarButtons.Position = UDim2.new(1, -110, 0, 0)
BarButtons.BackgroundTransparency = 1
BarButtons.Parent = TitleBar

local BarList = Instance.new("UIListLayout")
BarList.FillDirection = Enum.FillDirection.Horizontal
BarList.HorizontalAlignment = Enum.HorizontalAlignment.Right
BarList.VerticalAlignment = Enum.VerticalAlignment.Center
BarList.Padding = UDim.new(0, 8)
BarList.Parent = BarButtons

local function makeBarButton(text, color, parent)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 30, 0, 26)
    btn.BackgroundColor3 = color
    btn.Text = text
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.TextSize = 14
    btn.Font = Enum.Font.GothamBold
    btn.AutoButtonColor = false
    btn.Parent = parent

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 7)
    corner.Parent = btn

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.new(1, 1, 1)
    stroke.Thickness = 1
    stroke.Parent = btn

    btn.MouseEnter:Connect(function()
        tween(btn, {BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.15)}, 0.15)
    end)
    btn.MouseLeave:Connect(function()
        tween(btn, {BackgroundColor3 = color}, 0.15)
    end)

    return btn
end

local MinimizeBtn = makeBarButton("–", Theme.Accent, BarButtons)
local CloseBtn = makeBarButton("×", Theme.Danger, BarButtons)

-- Conteúdo (abas)
local Content = Instance.new("Frame")
Content.Name = "Content"
Content.Size = UDim2.new(1, 0, 1, -44)
Content.Position = UDim2.new(0, 0, 0, 44)
Content.BackgroundTransparency = 1
Content.Parent = Main

local TabHolder = Instance.new("Frame")
TabHolder.Name = "TabHolder"
TabHolder.Size = UDim2.new(0, 170, 1, -20)
TabHolder.Position = UDim2.new(0, 10, 0, 10)
TabHolder.BackgroundColor3 = Theme.Surface
TabHolder.BorderSizePixel = 0
TabHolder.Parent = Content

local TabCorner = Instance.new("UICorner")
TabCorner.CornerRadius = UDim.new(0, 12)
TabCorner.Parent = TabHolder

local TabStroke = Instance.new("UIStroke")
TabStroke.Color = Theme.Border
TabStroke.Thickness = 1
TabStroke.Parent = TabHolder

local TabList = Instance.new("UIListLayout")
TabList.SortOrder = Enum.SortOrder.LayoutOrder
TabList.Padding = UDim.new(0, 6)
TabList.Parent = TabHolder

local TabPadding = Instance.new("UIPadding")
TabPadding.PaddingTop = UDim.new(0, 8)
TabPadding.PaddingBottom = UDim.new(0, 8)
TabPadding.Parent = TabHolder

local PageHolder = Instance.new("Frame")
PageHolder.Name = "PageHolder"
PageHolder.Size = UDim2.new(1, -190, 1, -20)
PageHolder.Position = UDim2.new(0, 180, 0, 10)
PageHolder.BackgroundTransparency = 1
PageHolder.Parent = Content

-- Páginas
local Pages = {}
local PageOrder = {}
local TabButtons = {}

local function createPage(name)
    local page = Instance.new("ScrollingFrame")
    page.Name = name .. "Page"
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 4
    page.ScrollBarImageColor3 = Theme.Accent
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = false
    page.Parent = PageHolder

    local list = Instance.new("UIListLayout")
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Padding = UDim.new(0, 10)
    list.Parent = page

    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0, 12)
    padding.PaddingRight = UDim.new(0, 12)
    padding.PaddingTop = UDim.new(0, 12)
    padding.PaddingBottom = UDim.new(0, 12)
    padding.Parent = page

    Pages[name] = page
    table.insert(PageOrder, name)
    return page
end

local function createSection(page, title)
    local section = Instance.new("Frame")
    section.Name = title .. "Section"
    section.Size = UDim2.new(1, 0, 0, 28)
    section.BackgroundTransparency = 1
    section.Parent = page

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 0, 20)
    label.BackgroundTransparency = 1
    label.Text = title
    label.TextColor3 = Theme.TextDim
    label.TextSize = 13
    label.Font = Enum.Font.GothamBold
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = section

    local list = Instance.new("UIListLayout")
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Padding = UDim.new(0, 6)
    list.Parent = section

    return section
end

-- Botão de feature com toggle
local function createToggleButton(section, title, default, callback)
    local container = Instance.new("Frame")
    container.Size = UDim2.new(1, 0, 0, 38)
    container.BackgroundTransparency = 1
    container.Parent = section

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -44, 1, 0)
    btn.Position = UDim2.new(0, 0, 0, 0)
    btn.BackgroundColor3 = Theme.Surface
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.Parent = container

    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(0, 10)
    btnCorner.Parent = btn

    local btnStroke = Instance.new("UIStroke")
    btnStroke.Color = Theme.Border
    btnStroke.Thickness = 1
    btnStroke.Parent = btn

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(1, -56, 1, 0)
    titleLabel.Position = UDim2.new(0, 14, 0, 0)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Text = title
    titleLabel.TextColor3 = Theme.Text
    titleLabel.TextSize = 14
    titleLabel.Font = Enum.Font.Gotham
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.Parent = btn

    local stateLabel = Instance.new("TextLabel")
    stateLabel.Size = UDim2.new(0, 34, 1, 0)
    stateLabel.Position = UDim2.new(1, -46, 0, 0)
    stateLabel.BackgroundTransparency = 1
    stateLabel.Text = default and "ON" or "OFF"
    stateLabel.TextColor3 = default and Theme.Success or Theme.TextDim
    stateLabel.TextSize = 12
    stateLabel.Font = Enum.Font.GothamBold
    stateLabel.TextXAlignment = Enum.TextXAlignment.Right
    stateLabel.Parent = btn

    local toggle = Instance.new("Frame")
    toggle.Size = UDim2.new(0, 22, 0, 22)
    toggle.Position = UDim2.new(0, 12, 0.5, -11)
    toggle.BackgroundColor3 = default and Theme.Success or Theme.Border
    toggle.BorderSizePixel = 0
    toggle.Parent = btn

    local toggleCorner = Instance.new("UICorner")
    toggleCorner.CornerRadius = UDim.new(1, 0)
    toggleCorner.Parent = toggle

    local on = default or false

    local function apply()
        tween(toggle, {BackgroundColor3 = on and Theme.Success or Theme.Border}, 0.2)
        tween(toggle, {Position = on and UDim2.new(0, 30, 0.5, -11) or UDim2.new(0, 12, 0.5, -11)}, 0.2)
        stateLabel.Text = on and "ON" or "OFF"
        stateLabel.TextColor3 = on and Theme.Success or Theme.TextDim
        tween(btn, {BackgroundColor3 = on and Theme.SurfaceHover or Theme.Surface}, 0.2)
    end

    btn.MouseButton1Click:Connect(function()
        on = not on
        apply()
        if callback then
            task.spawn(callback, on)
        end
    end)

    btn.MouseEnter:Connect(function()
        tween(btn, {BackgroundColor3 = Theme.SurfaceHover}, 0.15)
    end)
    btn.MouseLeave:Connect(function()
        tween(btn, {BackgroundColor3 = on and Theme.SurfaceHover or Theme.Surface}, 0.15)
    end)

    return {Set = function(value) on = value; apply() end, Get = function() return on end}
end

local function createButton(section, title, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 34)
    btn.BackgroundColor3 = Theme.Accent
    btn.Text = title
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.TextSize = 14
    btn.Font = Enum.Font.GothamBold
    btn.AutoButtonColor = false
    btn.Parent = section

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = btn

    btn.MouseEnter:Connect(function()
        tween(btn, {BackgroundColor3 = Theme.AccentDark}, 0.15)
    end)
    btn.MouseLeave:Connect(function()
        tween(btn, {BackgroundColor3 = Theme.Accent}, 0.15)
    end)
    btn.MouseButton1Click:Connect(function()
        if callback then task.spawn(callback) end
    end)

    return btn
end

--// Abas
local function switchTab(name)
    for _, page in pairs(Pages) do
        page.Visible = (page.Name == name .. "Page")
    end
    for _, btn in pairs(TabButtons) do
        local isActive = btn.Name == name
        tween(btn, {BackgroundColor3 = isActive and Theme.Accent or Theme.Surface}, 0.2)
        local label = btn:FindFirstChildOfClass("TextLabel")
        if label then
            label.TextColor3 = isActive and Color3.new(1, 1, 1) or Theme.Text
        end
    end
end

local function addTab(name)
    local page = createPage(name)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -16, 0, 36)
    btn.BackgroundColor3 = Theme.Surface
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.LayoutOrder = #PageOrder
    btn.Name = name
    btn.Parent = TabHolder

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = btn

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -12, 1, 0)
    label.Position = UDim2.new(0, 10, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = name
    label.TextColor3 = Theme.Text
    label.TextSize = 14
    label.Font = Enum.Font.Gotham
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = btn

    btn.MouseButton1Click:Connect(function()
        switchTab(name)
    end)

    TabButtons[name] = btn
    return page
end

--// Helpers de jogo
local function getChar()
    return LocalPlayer.Character
end

local function getRoot()
    local char = getChar()
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local char = getChar()
    if not char then return nil end
    return char:FindFirstChildOfClass("Humanoid")
end

local function getTool()
    local char = getChar()
    if not char then return nil end
    return char:FindFirstChildOfClass("Tool")
end

local function findEnemies()
    local enemies = {}
    local folder = Workspace:FindFirstChild("Enemies")
    if not folder then return enemies end
    for _, e in ipairs(folder:GetChildren()) do
        local hum = e:FindFirstChildOfClass("Humanoid")
        local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
        if hum and hum.Health > 0 and part then
            table.insert(enemies, {Model = e, Humanoid = hum, Part = part})
        end
    end
    return enemies
end

local function getNearestEnemy(range)
    local root = getRoot()
    if not root then return nil end
    local closest, bestDist = nil, math.huge
    for _, e in ipairs(findEnemies()) do
        local d = (e.Part.Position - root.Position).Magnitude
        if d <= range and d < bestDist then
            bestDist = d
            closest = e
        end
    end
    return closest
end

local function fireRemote(name, ...)
    local net = ReplicatedStorage:FindFirstChild("Modules")
    if net then
        net = net:FindFirstChild("Net")
    end
    local rem = net and net:FindFirstChild(name)
    if rem then
        pcall(function() rem:FireServer(...) end)
    end
end

local function attackTarget(enemy)
    if not enemy then return end
    local root = getRoot()
    local tool = getTool()
    local part = enemy.Part
    if not root or not part then return end
    local dir = (part.Position - root.Position).Unit
    fireRemote("RE/RegisterAttack", 0)
    local lcr = tool and tool:FindFirstChild("LeftClickRemote")
    if lcr then
        pcall(function() lcr:FireServer(dir, 1) end)
    end
    fireRemote("RE/RegisterHit", part, {{enemy.Model, part}})
end

--// Estado global de features
local Features = {
    Farm = {Enabled = false, Thread = nil, Range = 1200},
    Speed = {Enabled = false, Thread = nil, Value = 40},
    Jump = {Enabled = false, Thread = nil, Value = 120},
    Vision = {Enabled = false, Thread = nil, Old = nil},
    HitRange = {Enabled = false, Value = 1200, Normal = 80},
    Noclip = {Enabled = false, Conn = nil},
    ESP = {Enabled = false, Conn = nil, Drawings = {}},
    AutoFruit = {Enabled = false, Thread = nil},
}

local function getHitRange()
    return Features.HitRange.Enabled and Features.HitRange.Value or Features.HitRange.Normal
end

--// Aba: Principal
local pageMain = addTab("Principal")
local secMain = createSection(pageMain, "Status")

createToggleButton(secMain, "Menu visível", true, function(on)
    State.Enabled = on
    Main.Visible = on
end)

createButton(secMain, "Reiniciar personagem", function()
    local char = getChar()
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then hum.Health = 0 end
    end
end)

createButton(secMain, "Rejoinar servidor", function()
    TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
end)

createButton(secMain, "Copiar JobId", function()
    if setclipboard then setclipboard(game.JobId) end
    notify("JobId copiado", Theme.Success, 2)
end)

--// Aba: Farm
local pageFarm = addTab("Farm")
local secFarm = createSection(pageFarm, "Auto Farm")

createToggleButton(secFarm, "Auto Farm Nível", false, function(on)
    Features.Farm.Enabled = on
    if on then
        Features.Farm.Thread = task.spawn(function()
            while Features.Farm.Enabled do
                local range = getHitRange()
                local enemy = getNearestEnemy(range)
                if enemy then
                    local root = getRoot()
                    local part = enemy.Part
                    if root and part then
                        local dir = (part.Position - root.Position).Unit
                        local keep = math.min(14, range)
                        root.CFrame = CFrame.new(part.Position - dir * keep)
                    end
                    attackTarget(enemy)
                end
                task.wait(0.12)
            end
            Features.Farm.Thread = nil
        end)
    else
        Features.Farm.Enabled = false
    end
end)

createToggleButton(secFarm, "Alcance de Golpe Infinito", false, function(on)
    Features.HitRange.Enabled = on
    notify("Alcance de golpe " .. (on and "infinito" or "padrão"), Theme.Accent, 2)
end)

createToggleButton(secFarm, "Coleta automática de frutos", false, function(on)
    Features.AutoFruit.Enabled = on
    if on then
        Features.AutoFruit.Thread = task.spawn(function()
            while Features.AutoFruit.Enabled do
                for _, obj in ipairs(Workspace:GetChildren()) do
                    if obj:IsA("Tool") and obj:FindFirstChild("Handle") then
                        local root = getRoot()
                        if root then
                            local d = (obj.Handle.Position - root.Position).Magnitude
                            if d <= 60 then
                                root.CFrame = CFrame.new(obj.Handle.Position)
                                task.wait(0.2)
                            end
                        end
                    end
                end
                task.wait(1)
            end
            Features.AutoFruit.Thread = nil
        end)
    else
        Features.AutoFruit.Enabled = false
    end
end)

createButton(secFarm, "TP para fruto mais próximo", function()
    local root = getRoot()
    if not root then return end
    local closest, bestDist = nil, math.huge
    for _, obj in ipairs(Workspace:GetChildren()) do
        if obj:IsA("Tool") and obj:FindFirstChild("Handle") then
            local d = (obj.Handle.Position - root.Position).Magnitude
            if d < bestDist then
                bestDist = d
                closest = obj
            end
        end
    end
    if closest then
        root.CFrame = CFrame.new(closest.Handle.Position)
        notify("Teleporte para fruto", Theme.Success, 2)
    else
        notify("Nenhum fruto encontrado", Theme.Warning, 2)
    end
end)

--// Aba: Jogador
local pagePlayer = addTab("Jogador")
local secPlayer = createSection(pagePlayer, "Movimento")

createToggleButton(secPlayer, "Speed Walk", false, function(on)
    Features.Speed.Enabled = on
    if on then
        Features.Speed.Thread = task.spawn(function()
            while Features.Speed.Enabled do
                local hum = getHumanoid()
                if hum then
                    hum.WalkSpeed = Features.Speed.Value
                end
                task.wait(0.1)
            end
            local hum = getHumanoid()
            if hum then hum.WalkSpeed = 16 end
            Features.Speed.Thread = nil
        end)
    else
        Features.Speed.Enabled = false
    end
end)

createToggleButton(secPlayer, "Jump Power", false, function(on)
    Features.Jump.Enabled = on
    if on then
        Features.Jump.Thread = task.spawn(function()
            while Features.Jump.Enabled do
                local hum = getHumanoid()
                if hum then
                    hum.JumpPower = Features.Jump.Value
                end
                task.wait(0.1)
            end
            local hum = getHumanoid()
            if hum then hum.JumpPower = 50 end
            Features.Jump.Thread = nil
        end)
    else
        Features.Jump.Enabled = false
    end
end)

createToggleButton(secPlayer, "Noclip (atravessar paredes)", false, function(on)
    Features.Noclip.Enabled = on
    if on then
        Features.Noclip.Conn = RunService.Stepped:Connect(function()
            local char = getChar()
            if char then
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") then
                        part.CanCollide = false
                    end
                end
            end
        end)
    else
        if Features.Noclip.Conn then
            Features.Noclip.Conn:Disconnect()
            Features.Noclip.Conn = nil
        end
        local char = getChar()
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = true
                end
            end
        end
    end
end)

createToggleButton(secPlayer, "Observation Haki (visão infinita)", false, function(on)
    Features.Vision.Enabled = on
    if on then
        local vr = LocalPlayer:FindFirstChild("VisionRadius")
        if vr and Features.Vision.Old == nil then
            Features.Vision.Old = vr.Value
        end
        Features.Vision.Thread = task.spawn(function()
            while Features.Vision.Enabled do
                local vr = LocalPlayer:FindFirstChild("VisionRadius")
                if vr then vr.Value = math.huge end
                task.wait(0.5)
            end
            Features.Vision.Thread = nil
        end)
    else
        Features.Vision.Enabled = false
        local vr = LocalPlayer:FindFirstChild("VisionRadius")
        if vr and Features.Vision.Old then
            vr.Value = Features.Vision.Old
        end
        Features.Vision.Old = nil
    end
end)

createButton(secPlayer, "Resetar Speed/Jump/Noclip", function()
    Features.Speed.Enabled = false
    Features.Jump.Enabled = false
    Features.Noclip.Enabled = false
    if Features.Noclip.Conn then
        Features.Noclip.Conn:Disconnect()
        Features.Noclip.Conn = nil
    end
    local hum = getHumanoid()
    if hum then
        hum.WalkSpeed = 16
        hum.JumpPower = 50
    end
    local char = getChar()
    if char then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = true
            end
        end
    end
    notify("Movimento resetado", Theme.Success, 2)
end)

--// Aba: Frutas
local pageFruit = addTab("Frutas")
local secFruit = createSection(pageFruit, "Devil Fruits")

createButton(secFruit, "Comprar fruto aleatório", function()
    fireRemote("RF/BeliPurchase", "RandomFruit")
end)

createButton(secFruit, "Armazenar fruto atual", function()
    fireRemote("RF/StoreFruit")
end)

createButton(secFruit, "Equipar fruto selecionado", function()
    local tool = getTool()
    if tool and tool:FindFirstChild("Handle") then
        local root = getRoot()
        if root then
            root.CFrame = tool.Handle.CFrame
            task.wait(0.1)
        end
    end
end)

createButton(secFruit, "Usar habilidade Z", function()
    local tool = getTool()
    if tool then
        pcall(function()
            local e = tool:FindFirstChild("Z") or tool:FindFirstChild("ZMove")
            if e then e:FireServer() end
        end)
    end
end)

createButton(secFruit, "Usar habilidade X", function()
    local tool = getTool()
    if tool then
        pcall(function()
            local e = tool:FindFirstChild("X") or tool:FindFirstChild("XMove")
            if e then e:FireServer() end
        end)
    end
end)

createButton(secFruit, "Usar habilidade C", function()
    local tool = getTool()
    if tool then
        pcall(function()
            local e = tool:FindFirstChild("C") or tool:FindFirstChild("CMove")
            if e then e:FireServer() end
        end)
    end
end)

createButton(secFruit, "Usar habilidade V", function()
    local tool = getTool()
    if tool then
        pcall(function()
            local e = tool:FindFirstChild("V") or tool:FindFirstChild("VMove")
            if e then e:FireServer() end
        end)
    end
end)

--// Aba: Combate
local pageCombat = addTab("Combate")
local secCombat = createSection(pageCombat, "PvP / Ataque")

createToggleButton(secCombat, "Aura de ataque (auto golpe)", false, function(on)
    Features.CombatAura = {Enabled = on, Thread = nil}
    if on then
        Features.CombatAura.Thread = task.spawn(function()
            while Features.CombatAura.Enabled do
                local enemy = getNearestEnemy(getHitRange())
                if enemy then
                    attackTarget(enemy)
                end
                task.wait(0.15)
            end
            Features.CombatAura.Thread = nil
        end)
    else
        Features.CombatAura.Enabled = false
    end
end)

createToggleButton(secCombat, "Kill Aura (alcance estendido)", false, function(on)
    Features.KillAura = {Enabled = on, Thread = nil}
    if on then
        Features.KillAura.Thread = task.spawn(function()
            while Features.KillAura.Enabled do
                local enemy = getNearestEnemy(Features.HitRange.Value)
                if enemy then
                    local root = getRoot()
                    local part = enemy.Part
                    if root and part then
                        local dir = (part.Position - root.Position).Unit
                        root.CFrame = CFrame.new(part.Position - dir * 10)
                    end
                    attackTarget(enemy)
                end
                task.wait(0.1)
            end
            Features.KillAura.Thread = nil
        end)
    else
        Features.KillAura.Enabled = false
    end
end)

createButton(secCombat, "TP para jogador mais próximo", function()
    local root = getRoot()
    if not root then return end
    local closest, bestDist = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local d = (p.Character.HumanoidRootPart.Position - root.Position).Magnitude
            if d < bestDist then
                bestDist = d
                closest = p
            end
        end
    end
    if closest then
        root.CFrame = CFrame.new(closest.Character.HumanoidRootPart.Position + Vector3.new(3, 0, 3))
        notify("TP para " .. closest.Name, Theme.Success, 2)
    else
        notify("Nenhum jogador por perto", Theme.Warning, 2)
    end
end)

--// Aba: Visuais
local pageVisuals = addTab("Visuais")
local secVisuals = createSection(pageVisuals, "ESP / Iluminação")

createToggleButton(secVisuals, "ESP de jogadores", false, function(on)
    Features.ESP.Enabled = on
    if on then
        Features.ESP.Drawings = {}
        Features.ESP.Conn = RunService.RenderStepped:Connect(function()
            local root = getRoot()
            for _, drawing in pairs(Features.ESP.Drawings) do
                drawing:Remove()
            end
            Features.ESP.Drawings = {}
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") and p.Character:FindFirstChildOfClass("Humanoid") and p.Character.Humanoid.Health > 0 then
                    local part = p.Character.HumanoidRootPart
                    local screenPos, onScreen = Workspace.CurrentCamera:WorldToViewportPoint(part.Position)
                    if onScreen then
                        local label = Drawing.new("Text")
                        label.Text = p.Name
                        label.Size = 18
                        label.Color = Theme.Text
                        label.Position = Vector2.new(screenPos.X, screenPos.Y - 25)
                        label.Visible = true
                        label.Center = true
                        label.Outline = true
                        label.OutlineColor = Color3.new(0, 0, 0)
                        table.insert(Features.ESP.Drawings, label)
                    end
                end
            end
        end)
    else
        if Features.ESP.Conn then
            Features.ESP.Conn:Disconnect()
            Features.ESP.Conn = nil
        end
        for _, drawing in pairs(Features.ESP.Drawings) do
            drawing:Remove()
        end
        Features.ESP.Drawings = {}
    end
end)

createToggleButton(secVisuals, "Brilho máximo (full bright)", false, function(on)
    if on then
        Features.BrightConn = RunService.RenderStepped:Connect(function()
            Lighting.Brightness = 3
            Lighting.ClockTime = 14
            Lighting.FogEnd = 100000
        end)
    else
        if Features.BrightConn then
            Features.BrightConn:Disconnect()
            Features.BrightConn = nil
        end
    end
end)

--// Aba: Diversos
local pageMisc = addTab("Diversos")
local secMisc = createSection(pageMisc, "Utilitários")

createButton(secMisc, "Copiar link do servidor", function()
    if setclipboard then setclipboard(game.JobId) end
    notify("JobId copiado", Theme.Success, 2)
end)

createButton(secMisc, "Rejoinar", function()
    TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
end)

createButton(secMisc, "Alterar tema do menu", function()
    Theme.Accent = Color3.fromRGB(math.random(100, 255), math.random(50, 200), 255)
    notify("Tema alterado", Theme.Accent, 2)
end)

--// Sistema de arrastar (PC + Mobile)
local function updateDrag(input)
    local delta = input.Position - State.DragStart
    Main.Position = UDim2.new(State.StartPos.X.Scale, State.StartPos.X.Offset + delta.X,
                                State.StartPos.Y.Scale, State.StartPos.Y.Offset + delta.Y)
end

local function beginDrag(input)
    State.Dragging = true
    State.DragStart = input.Position
    State.StartPos = Main.Position
    input.Changed:Connect(function()
        if input.UserInputState == Enum.UserInputState.End then
            State.Dragging = false
        end
    end)
end

TitleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        beginDrag(input)
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if State.Dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        updateDrag(input)
    end
end)

TitleBar.TouchTap:Connect(function() end)

--// Sistema de minimizar / restaurar
local function setMinimized(min)
    State.Minimized = min
    if min then
        tween(Main, {Size = UDim2.new(0, 560, 0, 44)}, 0.25)
        Content.Visible = false
        MinimizeBtn.Text = "+"
    else
        tween(Main, {Size = UDim2.new(0, 560, 0, 400)}, 0.25)
        Content.Visible = true
        MinimizeBtn.Text = "–"
    end
end

MinimizeBtn.MouseButton1Click:Connect(function()
    setMinimized(not State.Minimized)
end)

CloseBtn.MouseButton1Click:Connect(function()
    tween(Main, {Size = UDim2.new(0, 0, 0, 0), Position = UDim2.new(0.5, 0, 0.5, 0)}, 0.2)
    task.delay(0.2, function()
        ScreenGui:Destroy()
        notify("Menu fechado", Theme.Danger, 2)
    end)
end)

-- Inicializar: primeira aba ativa
switchTab("Principal")
TabButtons["Principal"].BackgroundColor3 = Theme.Accent
local firstLabel = TabButtons["Principal"]:FindFirstChildOfClass("TextLabel")
if firstLabel then firstLabel.TextColor3 = Color3.new(1, 1, 1) end

-- Tecla de atalho para abrir/fechar (RightControl no PC, também funciona em teclado mobile conectado)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.RightControl then
        State.Enabled = not State.Enabled
        Main.Visible = State.Enabled
        notify("Menu " .. (State.Enabled and "aberto" or "fechado"), Theme.Accent, 2)
    end
end)

notify("Menu carregado: " .. #PageOrder .. " abas", Theme.Accent, 3)
