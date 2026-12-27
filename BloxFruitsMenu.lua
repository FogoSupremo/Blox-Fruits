--[[
  Blox Fruits — Menu Externo (Luau)
  Tema: roxo. Arrastável em PC (mouse) e mobile (toque). Sistema de minimizar/restaurar.
  Executar com qualquer executor de Lua compatível com Roblox.
--]]

--// Serviços
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

--// Configuração visual (tema roxo)
local Theme = {
    Background = Color3.fromRGB(25, 20, 35),       -- fundo escuro roxo
    Surface = Color3.fromRGB(35, 28, 50),          -- painéis
    SurfaceHover = Color3.fromRGB(45, 36, 65),     -- hover
    Accent = Color3.fromRGB(160, 80, 255),         -- roxo principal
    AccentDark = Color3.fromRGB(120, 50, 200),     -- roxo escuro
    Text = Color3.fromRGB(235, 230, 245),          -- texto claro
    TextDim = Color3.fromRGB(160, 150, 180),       -- texto secundário
    Border = Color3.fromRGB(70, 50, 110),          -- borda
    Success = Color3.fromRGB(80, 220, 120),        -- verde
    Warning = Color3.fromRGB(240, 180, 60),        -- amarelo
    Danger = Color3.fromRGB(230, 70, 90),          -- vermelho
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

--// Criação da interface
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BloxFruitsMenu"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.new(0, 520, 0, 340)
Main.Position = UDim2.new(0.5, -260, 0.5, -170)
Main.BackgroundColor3 = Theme.Background
Main.BorderSizePixel = 0
Main.ClipsDescendants = true
Main.Active = true
Main.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = Main

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Theme.Border
MainStroke.Thickness = 1.5
MainStroke.Parent = Main

-- Título / barra superior
local TitleBar = Instance.new("Frame")
TitleBar.Name = "TitleBar"
TitleBar.Size = UDim2.new(1, 0, 0, 40)
TitleBar.BackgroundColor3 = Theme.Surface
TitleBar.BorderSizePixel = 0
TitleBar.Parent = Main

local TitleCorner = Instance.new("UICorner")
TitleCorner.CornerRadius = UDim.new(0, 12)
TitleCorner.Parent = TitleBar

-- Corta o arredondamento inferior da barra para unir ao corpo
local TitleBarFill = Instance.new("Frame")
TitleBarFill.Name = "Fill"
TitleBarFill.Size = UDim2.new(1, 0, 0.5, 0)
TitleBarFill.Position = UDim2.new(0, 0, 0.5, 0)
TitleBarFill.BackgroundColor3 = Theme.Surface
TitleBarFill.BorderSizePixel = 0
TitleBarFill.Parent = TitleBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Name = "Title"
TitleLabel.Size = UDim2.new(1, -80, 1, 0)
TitleLabel.Position = UDim2.new(0, 14, 0, 0)
TitleBar.BackgroundTransparency = 0
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "Blox Fruits"
TitleLabel.TextColor3 = Theme.Text
TitleLabel.TextSize = 18
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TitleBar

local SubTitleLabel = Instance.new("TextLabel")
SubTitleLabel.Name = "SubTitle"
SubTitleLabel.Size = UDim2.new(1, -80, 0, 16)
SubTitleLabel.Position = UDim2.new(0, 14, 1, -16)
SubTitleLabel.BackgroundTransparency = 1
SubTitleLabel.Text = "Menu externo • tema roxo"
SubTitleLabel.TextColor3 = Theme.TextDim
SubTitleLabel.TextSize = 12
SubTitleLabel.Font = Enum.Font.Gotham
SubTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
SubTitleLabel.Parent = TitleBar

-- Container de botões da barra superior (direita)
local BarButtons = Instance.new("Frame")
BarButtons.Name = "BarButtons"
BarButtons.Size = UDim2.new(0, 70, 1, 0)
BarButtons.Position = UDim2.new(1, -70, 0, 0)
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
    btn.Size = UDim2.new(0, 28, 0, 24)
    btn.BackgroundColor3 = color
    btn.Text = text
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.TextSize = 14
    btn.Font = Enum.Font.GothamBold
    btn.AutoButtonColor = false
    btn.Parent = parent

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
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
Content.Size = UDim2.new(1, 0, 1, -40)
Content.Position = UDim2.new(0, 0, 0, 40)
Content.BackgroundTransparency = 1
Content.Parent = Main

local TabHolder = Instance.new("Frame")
TabHolder.Name = "TabHolder"
TabHolder.Size = UDim2.new(0, 150, 1, -10)
TabHolder.Position = UDim2.new(0, 10, 0, 10)
TabHolder.BackgroundColor3 = Theme.Surface
TabHolder.BorderSizePixel = 0
TabHolder.Parent = Content

local TabCorner = Instance.new("UICorner")
TabCorner.CornerRadius = UDim.new(0, 10)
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
PageHolder.Size = UDim2.new(1, -170, 1, -20)
PageHolder.Position = UDim2.new(0, 160, 0, 10)
PageHolder.BackgroundTransparency = 1
PageHolder.Parent = Content

-- Páginas
local Pages = {}
local PageOrder = {}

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
    list.Padding = UDim.new(0, 8)
    list.Parent = page

    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0, 10)
    padding.PaddingRight = UDim.new(0, 10)
    padding.PaddingTop = UDim.new(0, 10)
    padding.PaddingBottom = UDim.new(0, 10)
    padding.Parent = page

    Pages[name] = page
    table.insert(PageOrder, name)
    return page
end

local function createSection(page, title)
    local section = Instance.new("Frame")
    section.Name = title .. "Section"
    section.Size = UDim2.new(1, 0, 0, 34)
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
    container.Size = UDim2.new(1, 0, 0, 36)
    container.BackgroundTransparency = 1
    container.Parent = section

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -40, 1, 0)
    btn.Position = UDim2.new(0, 0, 0, 0)
    btn.BackgroundColor3 = Theme.Surface
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.Parent = container

    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(0, 8)
    btnCorner.Parent = btn

    local btnStroke = Instance.new("UIStroke")
    btnStroke.Color = Theme.Border
    btnStroke.Thickness = 1
    btnStroke.Parent = btn

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(1, -50, 1, 0)
    titleLabel.Position = UDim2.new(0, 12, 0, 0)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Text = title
    titleLabel.TextColor3 = Theme.Text
    titleLabel.TextSize = 14
    titleLabel.Font = Enum.Font.Gotham
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.Parent = btn

    local stateLabel = Instance.new("TextLabel")
    stateLabel.Size = UDim2.new(0, 30, 1, 0)
    stateLabel.Position = UDim2.new(1, -42, 0, 0)
    stateLabel.BackgroundTransparency = 1
    stateLabel.Text = default and "ON" or "OFF"
    stateLabel.TextColor3 = default and Theme.Success or Theme.TextDim
    stateLabel.TextSize = 12
    stateLabel.Font = Enum.Font.GothamBold
    stateLabel.TextXAlignment = Enum.TextXAlignment.Right
    stateLabel.Parent = btn

    local toggle = Instance.new("Frame")
    toggle.Size = UDim2.new(0, 20, 0, 20)
    toggle.Position = UDim2.new(0, 10, 0.5, -10)
    toggle.BackgroundColor3 = default and Theme.Success or Theme.Border
    toggle.BorderSizePixel = 0
    toggle.Parent = btn

    local toggleCorner = Instance.new("UICorner")
    toggleCorner.CornerRadius = UDim.new(1, 0)
    toggleCorner.Parent = toggle

    local on = default or false

    btn.MouseButton1Click:Connect(function()
        on = not on
        tween(toggle, {BackgroundColor3 = on and Theme.Success or Theme.Border}, 0.2)
        tween(toggle, {Position = on and UDim2.new(0, 26, 0.5, -10) or UDim2.new(0, 10, 0.5, -10)}, 0.2)
        stateLabel.Text = on and "ON" or "OFF"
        stateLabel.TextColor3 = on and Theme.Success or Theme.TextDim
        tween(btn, {BackgroundColor3 = on and Theme.SurfaceHover or Theme.Surface}, 0.2)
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

    return {Set = function(value) on = value; stateLabel.Text = on and "ON" or "OFF"; stateLabel.TextColor3 = on and Theme.Success or Theme.TextDim; tween(toggle, {BackgroundColor3 = on and Theme.Success or Theme.Border}, 0.2); tween(toggle, {Position = on and UDim2.new(0, 26, 0.5, -10) or UDim2.new(0, 10, 0.5, -10)}, 0.2) end, Get = function() return on end}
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
            label.TextColor3 = isActive and Color3.new(1,1,1) or Theme.Text
        end
    end
end

local TabButtons = {}
local function addTab(name)
    local page = createPage(name)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -16, 0, 32)
    btn.BackgroundColor3 = Theme.Surface
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.LayoutOrder = #PageOrder
    btn.Name = name
    btn.Parent = TabHolder

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = btn

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -10, 1, 0)
    label.Position = UDim2.new(0, 8, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = name
    label.TextColor3 = Theme.Text
    label.TextSize = 13
    label.Font = Enum.Font.Gotham
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = btn

    btn.MouseButton1Click:Connect(function()
        switchTab(name)
    end)

    TabButtons[name] = btn
    return page
end

--// Páginas e conteúdo de exemplo (Blox Fruits)
local pageMain = addTab("Principal")
local pageFarm = addTab("Farm")
local pagePlayer = addTab("Jogador")
local pageMisc = addTab("Diversos")

local secMain = createSection(pageMain, "Status")
createButton(secMain, "Reiniciar personagem", function()
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then hum.Health = 0 end
    end
end)

createToggleButton(secMain, "Menu visível", true, function(on)
    State.Enabled = on
    Main.Visible = on
end)

local secFarm = createSection(pageFarm, "Auto Farm")
local FarmEnabled = false
local FarmThread = nil

-- Alvo mais próximo dentro do alcance de golpe configurado
local function getNearestEnemy(range)
    local closest, bestDist = nil, math.huge
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return nil end
    for _, e in ipairs(enemies:GetChildren()) do
        local hum = e:FindFirstChildOfClass("Humanoid")
        local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
        if hum and hum.Health > 0 and part and e ~= char then
            local d = (part.Position - root.Position).Magnitude
            if d <= range and d < bestDist then
                bestDist = d
                closest = e
            end
        end
    end
    return closest, bestDist
end

-- Ataque corpo a corpo com alcance estendido (replica RegisterAttack / RegisterHit / LeftClickRemote do Blox Fruits)
local function attackTarget(enemy)
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local tool = char and char:FindFirstChildOfClass("Tool")
    if not root or not enemy then return end
    local part = enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart
    if not part then return end
    local dir = (part.Position - root.Position).Unit
    local Net = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
    local RegisterAttack = Net and Net:FindFirstChild("RE/RegisterAttack")
    local RegisterHit = Net and Net:FindFirstChild("RE/RegisterHit")
    if RegisterAttack then
        pcall(function() RegisterAttack:FireServer(0) end)
    end
    local lcr = tool and tool:FindFirstChild("LeftClickRemote")
    if lcr then
        pcall(function() lcr:FireServer(dir, 1) end)
    end
    if RegisterHit then
        pcall(function() RegisterHit:FireServer(part, {{enemy, part}}) end)
    end
end

createToggleButton(secFarm, "Auto Farm Nível", false, function(on)
    FarmEnabled = on
    if on then
        FarmThread = task.spawn(function()
            while FarmEnabled do
                local range = getHitRange()
                local enemy = getNearestEnemy(range)
                if enemy then
                    local char = LocalPlayer.Character
                    local root = char and char:FindFirstChild("HumanoidRootPart")
                    local part = enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart
                    if root and part then
                        -- aproxima o suficiente para o golpe conectar, sem exigir col corpo a corpo
                        local dir = (part.Position - root.Position).Unit
                        local keep = math.min(14, range)
                        root.CFrame = CFrame.new(part.Position - dir * keep)
                    end
                    attackTarget(enemy)
                end
                task.wait(0.12)
            end
            FarmThread = nil
        end)
    else
        FarmEnabled = false
    end
end)
createToggleButton(secFarm, "Coleta automática de frutos", false, function(on)
    -- FILL: detectar frutos próximos e coletar
end)
createButton(secFarm, "TP para fruto mais próximo", function()
    -- FILL: implementar teleporte para fruto no mapa
end)

--// Estado de alcance de golpe (soco / espada / fruto) e Observation Haki
local RangeOld = nil
local RangeEnabled = false
local RangeThread = nil

local HitRange = {
    Enabled = false,
    Value = 1200,   -- alcance estendido em studs quando ligado
    Normal = 80,    -- alcance padrão de ataque corpo a corpo do jogo
}

local function getHitRange()
    return HitRange.Enabled and HitRange.Value or HitRange.Normal
end

local secPlayer = createSection(pagePlayer, "Jogador")
createToggleButton(secPlayer, "Speed Walk", false, function(on)
    -- FILL: alterar WalkSpeed do Humanoid
end)
createToggleButton(secPlayer, "Jump Power", false, function(on)
    -- FILL: alterar JumpPower do Humanoid
end)

createToggleButton(secPlayer, "Range Infinito (Observation Haki)", false, function(on)
    if on then
        local vr = LocalPlayer:FindFirstChild("VisionRadius")
        if vr and RangeOld == nil then
            RangeOld = vr.Value
        end
        RangeEnabled = true
        RangeThread = task.spawn(function()
            while RangeEnabled do
                local vr = LocalPlayer:FindFirstChild("VisionRadius")
                if vr then vr.Value = math.huge end
                task.wait(0.5)
            end
            RangeThread = nil
        end)
    else
        RangeEnabled = false
        local vr = LocalPlayer:FindFirstChild("VisionRadius")
        if vr and RangeOld then
            vr.Value = RangeOld
        end
        RangeOld = nil
    end
end)
createToggleButton(secPlayer, "Alcance de Golpe Infinito (Soco/Espada)", false, function(on)
    HitRange.Enabled = on
    notify("Alcance de golpe " .. (on and "infinito" or "padrão"), Theme.Accent, 2)
end)
createButton(secPlayer, "ResetarSpeed/Jump", function()
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = 16
            hum.JumpPower = 50
        end
    end
end)

local secMisc = createSection(pageMisc, "Utilitários")
createButton(secMisc, "Copiar link do servidor", function()
    setclipboard and setclipboard(game.JobId)
end)
createButton(secMisc, "Rejoinar", function()
    TeleportService = game:GetService("TeleportService")
    TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
end)

--// Notificação
local function notify(text, color, duration)
    duration = duration or 3
    color = color or Theme.Text
    local notif = Instance.new("Frame")
    notif.Size = UDim2.new(0, 260, 0, 50)
    notif.Position = UDim2.new(1, 10, 1, -70)
    notif.BackgroundColor3 = Theme.Background
    notif.Parent = ScreenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = notif

    local stroke = Instance.new("UIStroke")
    stroke.Color = color or Theme.Border
    stroke.Thickness = 1.5
    stroke.Parent = notif

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -20, 1, 0)
    label.Position = UDim2.new(0, 10, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = color or Theme.Text
    label.TextSize = 14
    label.Font = Enum.Font.Gotham
    label.TextWrapped = true
    label.Parent = notif

    tween(notif, {Position = UDim2.new(1, -270, 1, -70)}, 0.3)
    task.delay(duration, function()
        tween(notif, {Position = UDim2.new(1, 10, 1, -70), BackgroundTransparency = 1}, 0.3)
        task.delay(0.3, function() notif:Destroy() end)
    end)
end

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

-- PC: mouse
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

-- Suporte multi-toque móvel: arrastar por qualquer dedo na barra
TitleBar.TouchTap:Connect(function() end) -- evita conflito de foco

--// Sistema de minimizar / restaurar
local function setMinimized(min)
    State.Minimized = min
    if min then
        tween(Main, {Size = UDim2.new(0, 520, 0, 40)}, 0.25)
        Content.Visible = false
        MinimizeBtn.Text = "+"
    else
        tween(Main, {Size = UDim2.new(0, 520, 0, 340)}, 0.25)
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

--// FILL: adicionar offsets/endpoints reais do Blox Fruits aqui (distância, alvos, frutos, NPCs).
-- Exemplo de preenchimento:
// FILL: auto farm — procurar Workspace.Enemies, validar Humanoid.Health > 0, calcular magnitude até LocalPlayer.Character.HumanoidRootPart, mover Character até o alvo e acionar ataque remoto (ReplicatedStorage ou use tool). Validar Build: string "Level" na GUI do jogo, remoto de ataque via namecall no ReplicatedStorage.
