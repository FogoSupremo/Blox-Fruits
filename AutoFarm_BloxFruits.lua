--[[
╔══════════════════════════════════════════════════════════════════════╗
║  Blox Fruits — Auto Farm Suite                                    ║
║  Linguagem: Luau (Roblox)                                         ║
║  Runtime: executor de Roblox                                      ║
║  Alvo: Blox Fruits                                                ║
║                                                                   ║
║  Recursos:                                                        ║
║   • Auto Farm com sub-menu móvel (seta ao lado da opção)          ║
║   • Voo automático acima do NPC (sem toggle de voo)               ║
║   • Alcance de soco aumentado (HitRange)                          ║
║   • Auto Aura — Armamento (Haki)                                  ║
║   • Auto Quest — missão de acordo com o nível                   ║
║   • Auto Kill — ataca o NPC sozinho com o item selecionado        ║
║   • Seletor de arma/item para ataque                              ║
╚══════════════════════════════════════════════════════════════════════╝

Valores marcados com "-- FILL:" dependem da build atual do jogo e
devem ser preenchidos antes de usar. Instruções no README.md deste projeto.
--]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    local signal = Players:GetPropertyChangedSignal("LocalPlayer")
    while not LocalPlayer do
        signal:Wait()
        LocalPlayer = Players.LocalPlayer
    end
end

--------------------------------------------------------------------------------
-- CONFIGURAÇÃO (preencher os itens marcados com FILL — veja README.md)
--------------------------------------------------------------------------------
local CFG = {
    -- Master
    AutoFarm = false,
    -- Sub-opções do Auto Farm (funcionam apenas enquanto o master estiver ligado)
    AutoAura = false,
    AutoQuest = false,
    AutoKill = true,                 -- não pode ser desligado enquanto estiver farmando
    SafeDistanceAttack = true,
    -- Pasta do Workspace que contém os NPCs inimigos
    -- FILL: abrir o Explorer do jogo (ex. Dex Explorer) e localizar a pasta que
    -- guarda os modelos de NPC. Nome típico: "Enemies".
    EnemiesFolderName = "Enemies",
    -- Distância máxima para considerar um inimigo elegível ao farme
    MaxTargetDistance = 500,
    -- Altura em studs acima do NPC quando voando (voo é automático, sem toggle)
    FlyHeight = 30,
    -- Alcance do soco: distância horizontal mantida do NPC ao atacar
    HitRange = 30,
    -- Tecla do Armamento/Haki
    -- FILL: descobrir qual tecla ativa o Armament no jogo
    AuraKey = Enum.KeyCode.Y,
    -- Intervalo entre pressiones da tecla de Aura (segundos)
    AuraInterval = 2.5,
    -- Intervalo entre ataques (segundos)
    AttackInterval = 0.4,
    -- Arma/Item selecionado para atacar (objeto Tool ou nil)
    Weapon = nil,
    -- Missões por faixa de nível
    -- FILL: preencher com nomes reais de missão do jogo. Obter com RemoteSpy
    -- ao falar com os NPCs de missão.
    QuestByLevel = {
        { min = 1, max = 9, name = "BanditQuest1" },
        { min = 10, max = 19, name = "MonkeyQuest1" },
        { min = 20, max = 29, name = "GorillaQuest1" },
    },
}

--------------------------------------------------------------------------------
-- ESTADO
--------------------------------------------------------------------------------
local State = {
    Threads = {},
    SubMenu = nil,
    SubOpen = false,
    DropFrame = nil,
    HoverTarget = nil,               -- alvo atual sobre o qual o player pair/voa
    HoverDir = Vector3.new(1, 0, 0), -- direção fixa do deslocamento horizontal
    SubMenuBtns = {},                -- referências aos toggles do sub-menu
}

--------------------------------------------------------------------------------
-- HELPERS
--------------------------------------------------------------------------------
local function getCharacter()
    return LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
end

local function getHRP()
    local char = getCharacter()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local char = getCharacter()
    return char and char:FindFirstChildOfClass("Humanoid")
end

local function getEnemiesFolder()
    return Workspace:FindFirstChild(CFG.EnemiesFolderName, true)
end

local function getEnemies()
    local folder = getEnemiesFolder()
    local list = {}
    if folder then
        for _, obj in ipairs(folder:GetChildren()) do
            if obj:IsA("Model") then
                local hum = obj:FindFirstChildOfClass("Humanoid")
                local root = obj:FindFirstChild("HumanoidRootPart")
                if hum and root and hum.Health > 0 then
                    table.insert(list, obj)
                end
            end
        end
    end
    return list
end

local function getNearestEnemy()
    local hrp = getHRP()
    if not hrp then return nil end
    local best, bestDist = nil, CFG.MaxTargetDistance
    for _, enemy in ipairs(getEnemies()) do
        local root = enemy:FindFirstChild("HumanoidRootPart")
        local hum = enemy:FindFirstChildOfClass("Humanoid")
        if root and hum and hum.Health > 0 then
            local d = (root.Position - hrp.Position).Magnitude
            if d < bestDist then
                bestDist, best = d, enemy
            end
        end
    end
    return best
end

local function getLevel()
    local stats = LocalPlayer:FindFirstChild("leaderstats")
    if stats then
        local lvl = stats:FindFirstChild("Level") or stats:FindFirstChild("Nível") or stats:FindFirstChild("Level ")
        if lvl then return tonumber(lvl.Value) end
    end
    -- FILL: algumas builds guardam o nível em PlayerGui, Attributes ou via remote
    return 1
end

local function questNameForLevel(level)
    for _, entry in ipairs(CFG.QuestByLevel) do
        if level >= entry.min and level <= entry.max then
            return entry.name
        end
    end
    return nil
end

local function getBackpackTools()
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    local out = {}
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") then table.insert(out, t) end
        end
    end
    local char = getCharacter()
    if char then
        for _, t in ipairs(char:GetChildren()) do
            if t:IsA("Tool") then table.insert(out, t) end
        end
    end
    return out
end

local function equipTool(tool)
    if not tool then return end
    local hum = getHumanoid()
    local char = getCharacter()
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    if not hum or not char or not bp then return end
    if tool.Parent == char then return end
    if tool.Parent == bp then
        hum:EquipTool(tool)
    end
end

local function getEquippedTool()
    local char = getCharacter()
    if not char then return nil end
    for _, c in ipairs(char:GetChildren()) do
        if c:IsA("Tool") then return c end
    end
    return nil
end

-- Ataque real com a tool selecionada. Ativa a tool diretamente (não re-busca
-- a tool equipada, que demora um frame a replicar depois do EquipTool).
local function attackWith(tool)
    if not tool then return end
    pcall(function()
        tool:Activate()
    end)
    -- FILL: se o jogo exigir ataque por remote, disparar aqui, ex.:
    -- ReplicatedStorage.Remotes.CommF_:InvokeServer("Click", tool)
end

-- Ponto de ataque: fica a HitRange do inimigo, na altura do voo, de frente para ele
local function safePosition(enemyRoot, distance, dir)
    if not enemyRoot then return CFrame.new(0, 0, 0) end
    local direction = dir or Vector3.new(1, 0, 0)
    local targetPos = enemyRoot.Position + direction * (distance or CFG.HitRange)
    targetPos = Vector3.new(targetPos.X, enemyRoot.Position.Y + CFG.FlyHeight, targetPos.Z)
    return CFrame.new(targetPos, enemyRoot.Position)
end

--------------------------------------------------------------------------------
-- NOTIFICAÇÃO / STATUS
--------------------------------------------------------------------------------
local StatusLabel = nil
local function notify(text, color)
    pcall(function()
        if StatusLabel then
            StatusLabel.Text = text
            StatusLabel.TextColor3 = color or Color3.fromRGB(160, 160, 170)
        end
    end)
end

--------------------------------------------------------------------------------
-- AUTO AURA (ARMAMENTO)
--------------------------------------------------------------------------------
local function isAuraActive()
    -- FILL: detectar se Armament está ativo (ícone no PlayerGui, Attribute,
    -- buff do character). Retornar true evita pressionar a tecla à toa.
    return false
end

local function pressAuraKey()
    pcall(function()
        -- FILL: conferir ordem de argumentos no seu executor;
        -- assinatura típica: SendKeyEvent(isPressed, keyCode, repeatCount, source)
        VirtualInputManager:SendKeyEvent(false, CFG.AuraKey, 0, game)
        task.wait(0.1)
        VirtualInputManager:SendKeyEvent(true, CFG.AuraKey, 0, game)
    end)
end

--------------------------------------------------------------------------------
-- AUTO QUEST
--------------------------------------------------------------------------------
local QuestNPCCache = {}
local function refreshQuestNPCCache()
    QuestNPCCache = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and obj:FindFirstChild("Humanoid") and obj:FindFirstChild("HumanoidRootPart") then
            local n = obj.Name:lower()
            if n:find("quest") then
                table.insert(QuestNPCCache, obj)
            end
        end
    end
end

local function findQuestNPC()
    local hrp = getHRP()
    if not hrp then return nil end
    local best, bestDist = nil, math.huge
    for _, npc in ipairs(QuestNPCCache) do
        local root = npc:FindFirstChild("HumanoidRootPart")
        if root then
            local d = (root.Position - hrp.Position).Magnitude
            if d < bestDist then
                bestDist, best = d, npc
            end
        end
    end
    return best
end

local function startQuest(questName)
    local level = getLevel()
    pcall(function()
        -- FILL: substituir pelo remote real descoberto com RemoteSpy/Dex.
        -- Exemplo comum (ajustar para a build atual):
        -- ReplicatedStorage.Remotes.CommF_:InvokeServer("StartQuest", questName, level)
    end)
end

--------------------------------------------------------------------------------
-- THREADS / LOOPS
--------------------------------------------------------------------------------
local function stopThread(name)
    if State.Threads[name] then
        task.cancel(State.Threads[name])
        State.Threads[name] = nil
    end
end

local function startThread(name, fn)
    stopThread(name)
    State.Threads[name] = task.spawn(fn)
end

-- Voo contínuo acima do alvo: posiciona o player pairando (não teleporte único).
-- Roda a cada frame via task.wait() enquanto houver alvo e Auto Farm ligado.
local function hoverLoop()
    while true do
        if CFG.AutoFarm and State.HoverTarget then
            local root = State.HoverTarget:FindFirstChild("HumanoidRootPart")
            local myHum = getHumanoid()
            local myHrp = getHRP()
            if root and myHum and myHrp then
                myHum.PlatformStand = true
                myHum.AutoRotate = false
                myHrp.CFrame = safePosition(root, CFG.HitRange, State.HoverDir)
            end
        else
            -- Sem alvo ou farm desligado: devolve controles normais ao personagem
            local myHum = getHumanoid()
            if myHum then
                myHum.PlatformStand = false
                myHum.AutoRotate = true
            end
        end
        task.wait()
    end
end

local function autoFarmLoop()
    while true do
        if CFG.AutoFarm then
            local enemy = getNearestEnemy()
            if enemy then
                local root = enemy:FindFirstChild("HumanoidRootPart")
                local hum = enemy:FindFirstChildOfClass("Humanoid")
                local myHrp = getHRP()
                if root and hum and hum.Health > 0 and myHrp then
                    -- Trava o alvo e a direção de deslocamento (parado = não orbita)
                    State.HoverTarget = enemy
                    local d = myHrp.Position - root.Position
                    if d.Magnitude == 0 then
                        d = Vector3.new(1, 0, 0)
                    else
                        d = d.Unit
                    end
                    State.HoverDir = d
                    -- Auto Kill: equipa o item selecionado e ataca o npc com ele
                    local tool = CFG.Weapon or getEquippedTool()
                    if tool then
                        equipTool(tool)
                        task.wait() -- deixa o equip replicar antes de ativar
                        attackWith(tool)
                    end
                else
                    State.HoverTarget = nil
                end
            else
                State.HoverTarget = nil
            end
            task.wait(CFG.AttackInterval)
        else
            State.HoverTarget = nil
            task.wait(0.2)
        end
    end
end

local function autoAuraLoop()
    local failStreak = 0
    while true do
        if CFG.AutoFarm and CFG.AutoAura then
            if not isAuraActive() then
                pressAuraKey()
                failStreak = failStreak + 1
                -- Se mesmo após tentativas o Armamento não estiver ativo,
                -- o player não tem a aura: avisa e desliga a opção sozinho.
                if failStreak >= 3 then
                    notify("Sem Armamento detectado. Auto Aura desligado.", Color3.fromRGB(220, 60, 60))
                    CFG.AutoAura = false
                    local btn = State.SubMenuBtns.AutoAura
                    if btn then
                        btn.Text = "○ DESLIGADO"
                        btn.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
                    end
                    failStreak = 0
                end
            else
                failStreak = 0
            end
            task.wait(CFG.AuraInterval)
        else
            failStreak = 0
            task.wait(0.2)
        end
    end
end

local function autoQuestLoop()
    refreshQuestNPCCache()
    local cacheTimer = 0
    while true do
        if CFG.AutoFarm and CFG.AutoQuest then
            cacheTimer = cacheTimer + 1
            if cacheTimer >= 50 then
                refreshQuestNPCCache()
                cacheTimer = 0
            end
            local qName = questNameForLevel(getLevel())
            if qName then
                local npc = findQuestNPC()
                local myHrp = getHRP()
                if npc and myHrp then
                    local nRoot = npc:FindFirstChild("HumanoidRootPart")
                    if nRoot then
                        local d = (nRoot.Position - myHrp.Position).Magnitude
                        if d > 14 then
                            myHrp.CFrame = CFrame.new(nRoot.Position + Vector3.new(0, 3, 0), nRoot.Position)
                        else
                            startQuest(qName)
                            task.wait(2)
                        end
                    end
                end
            end
            task.wait(1)
        else
            task.wait(0.2)
        end
    end
end

--------------------------------------------------------------------------------
-- INTERFACE
--------------------------------------------------------------------------------
local C = {
    Background = Color3.fromRGB(25, 25, 30),
    Panel = Color3.fromRGB(35, 35, 45),
    Row = Color3.fromRGB(45, 45, 55),
    Accent = Color3.fromRGB(0, 170, 255),
    Green = Color3.fromRGB(0, 200, 80),
    Red = Color3.fromRGB(220, 60, 60),
    Text = Color3.fromRGB(240, 240, 240),
    TextDim = Color3.fromRGB(160, 160, 170),
    Border = Color3.fromRGB(60, 60, 70),
}

local function create(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props) do
        inst[k] = v
    end
    if parent then inst.Parent = parent end
    return inst
end

local GuiParent = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    or game:FindFirstChildOfClass("CoreGui")
    or game

local ScreenGui = create("ScreenGui", {
    Name = "BloxFruitsAutoFarm",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, GuiParent)

-- Botão flutuante para abrir/fechar o menu
local OpenButton = create("TextButton", {
    Size = UDim2.new(0, 40, 0, 40),
    Position = UDim2.new(0, 20, 0, 200),
    BackgroundColor3 = C.Accent,
    BorderSizePixel = 0,
    Text = "BF",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 16,
    Parent = ScreenGui,
})
create("UICorner", { CornerRadius = UDim.new(0, 10) }, OpenButton)

-- Janela principal
local MainFrame = create("Frame", {
    Name = "Main",
    Size = UDim2.new(0, 340, 0, 560),
    Position = UDim2.new(0, 120, 0, 110),
    BackgroundColor3 = C.Panel,
    BorderSizePixel = 0,
    Parent = ScreenGui,
    Visible = true,
})
create("UICorner", { CornerRadius = UDim.new(0, 8) }, MainFrame)
create("UIStroke", { Color = C.Border, Thickness = 1 }, MainFrame)

create("TextLabel", {
    Size = UDim2.new(1, -40, 0, 24),
    Position = UDim2.new(0, 10, 0, 8),
    BackgroundTransparency = 1,
    Text = "Blox Fruits — Auto Farm",
    TextColor3 = C.Text,
    Font = Enum.Font.GothamBold,
    TextSize = 16,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = MainFrame,
})

local CloseButton = create("TextButton", {
    Size = UDim2.new(0, 24, 0, 24),
    Position = UDim2.new(1, -30, 0, 8),
    BackgroundColor3 = C.Red,
    Text = "X",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    Parent = MainFrame,
})
create("UICorner", { CornerRadius = UDim.new(0, 6) }, CloseButton)
CloseButton.MouseButton1Click:Connect(function()
    MainFrame.Visible = false
end)

OpenButton.MouseButton1Click:Connect(function()
    MainFrame.Visible = not MainFrame.Visible
end)

UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        MainFrame.Visible = not MainFrame.Visible
    end
end)

-- Arrastar janelas (serve tanto para a principal quanto para o sub-menu móvel)
local DraggingFrame = nil
local DragStart = nil
local StartPos = nil

local function makeDraggable(frame)
    frame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            DraggingFrame = frame
            DragStart = input.Position
            StartPos = frame.Position
        end
    end)
    frame.InputEnded:Connect(function()
        if DraggingFrame == frame then
            DraggingFrame = nil
        end
    end)
end

UserInputService.InputChanged:Connect(function(input)
    if DraggingFrame and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - DragStart
        DraggingFrame.Position = UDim2.new(
            StartPos.X.Scale, StartPos.X.Offset + delta.X,
            StartPos.Y.Scale, StartPos.Y.Offset + delta.Y
        )
    end
end)

makeDraggable(MainFrame)

-- Container de opções
local Container = create("ScrollingFrame", {
    Size = UDim2.new(1, -20, 1, -90),
    Position = UDim2.new(0, 10, 0, 42),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollBarThickness = 6,
    ScrollBarImageColor3 = C.Accent,
    Parent = MainFrame,
})
create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, Container)
create("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2), PaddingTop = UDim.new(0, 2) }, Container)

StatusLabel = create("TextLabel", {
    Size = UDim2.new(1, -20, 0, 22),
    Position = UDim2.new(0, 10, 1, -26),
    BackgroundTransparency = 1,
    Text = "Pronto.",
    TextColor3 = C.TextDim,
    Font = Enum.Font.Gotham,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = MainFrame,
})

local function applyToggle(btn, value)
    if value then
        btn.Text = "● LIGADO"
        btn.BackgroundColor3 = C.Green
    else
        btn.Text = "○ DESLIGADO"
        btn.BackgroundColor3 = C.Red
    end
end

-- Cria uma linha: rótulo + botão toggle vinculado a CFG[field]
-- canToggle (opcional): função que retorna se o clique é permitido.
local function createToggleRow(text, field, parent, canToggle)
    parent = parent or Container
    local row = create("Frame", {
        Size = UDim2.new(1, -4, 0, 40),
        BackgroundColor3 = C.Row,
        BorderSizePixel = 0,
        Parent = parent,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 6) }, row)

    local label = create("TextLabel", {
        Size = UDim2.new(0, 170, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = C.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })

    local btn = create("TextButton", {
        Size = UDim2.new(0, 100, 0, 26),
        Position = UDim2.new(1, -110, 0, 7),
        BackgroundColor3 = C.Red,
        Text = "○ DESLIGADO",
        TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        Parent = row,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)

    local value = CFG[field]
    applyToggle(btn, value)
    btn.MouseButton1Click:Connect(function()
        if canToggle and not canToggle() then return end
        value = not value
        CFG[field] = value
        applyToggle(btn, value)
    end)
    return btn
end

-- ---------- Auto Farm (master + seta do sub-menu) ----------
local farmRow = create("Frame", {
    Size = UDim2.new(1, -4, 0, 40),
    BackgroundColor3 = C.Row,
    BorderSizePixel = 0,
    Parent = Container,
})
create("UICorner", { CornerRadius = UDim.new(0, 6) }, farmRow)

local farmLabel = create("TextLabel", {
    Size = UDim2.new(0, 150, 1, 0),
    Position = UDim2.new(0, 10, 0, 0),
    BackgroundTransparency = 1,
    Text = "Auto Farm",
    TextColor3 = C.Text,
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = farmRow,
})

local farmToggle = create("TextButton", {
    Size = UDim2.new(0, 90, 0, 26),
    Position = UDim2.new(1, -140, 0, 7),
    BackgroundColor3 = C.Red,
    Text = "○ DESLIGADO",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    Parent = farmRow,
})
create("UICorner", { CornerRadius = UDim.new(0, 6) }, farmToggle)
applyToggle(farmToggle, false)

local arrowBtn = create("TextButton", {
    Size = UDim2.new(0, 34, 0, 26),
    Position = UDim2.new(1, -40, 0, 7),
    BackgroundColor3 = C.Accent,
    Text = "▶",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    Parent = farmRow,
})
create("UICorner", { CornerRadius = UDim.new(0, 6) }, arrowBtn)

local function syncSubMenuButtons()
    local b = State.SubMenuBtns
    if not b then return end
    if b.AutoAura then applyToggle(b.AutoAura, CFG.AutoAura) end
    if b.AutoQuest then applyToggle(b.AutoQuest, CFG.AutoQuest) end
    if b.AutoKill then applyToggle(b.AutoKill, CFG.AutoKill) end
end

farmToggle.MouseButton1Click:Connect(function()
    local v = not CFG.AutoFarm
    CFG.AutoFarm = v
    applyToggle(farmToggle, v)
    if v then
        -- Ao ligar o Auto Farm, as opções que dependem de matar NPC ligam sozinhas
        CFG.AutoAura = true
        CFG.AutoQuest = true
        CFG.AutoKill = true
        syncSubMenuButtons()
        notify("Auto Farm ligado — Aura, Quest e Kill automáticos.", C.Green)
    else
        notify("Auto Farm desligado.", C.TextDim)
    end
end)

-- ---------- Sub-menu (abre ao clicar na seta; é móvel) ----------
local function closeSubMenu()
    if State.SubMenu then
        State.SubMenu:Destroy()
        State.SubMenu = nil
    end
    State.SubOpen = false
    arrowBtn.Text = "▶"
    State.SubMenuBtns = {}
end

local function openSubMenu()
    closeSubMenu()
    State.SubOpen = true
    arrowBtn.Text = "▼"

    local abs = MainFrame.AbsolutePosition
    local size = MainFrame.AbsoluteSize
    local sub = create("Frame", {
        Name = "SubMenu",
        Size = UDim2.new(0, 250, 0, 360),
        Position = UDim2.new(0, abs.X + size.X + 12, 0, abs.Y),
        BackgroundColor3 = C.Panel,
        BorderSizePixel = 0,
        Parent = ScreenGui,
        ZIndex = 20,
        Visible = true,
    })
    State.SubMenu = sub
    create("UICorner", { CornerRadius = UDim.new(0, 8) }, sub)
    create("UIStroke", { Color = C.Border, Thickness = 1 }, sub)
    makeDraggable(sub) -- sub-menu também pode ser arrastado pela tela

    create("TextLabel", {
        Size = UDim2.new(1, -10, 0, 20),
        Position = UDim2.new(0, 10, 0, 6),
        BackgroundTransparency = 1,
        Text = "Opções do Auto Farm",
        TextColor3 = C.Accent,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = sub,
    })

    local sContainer = create("ScrollingFrame", {
        Size = UDim2.new(1, -10, 1, -40),
        Position = UDim2.new(0, 5, 0, 30),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = C.Accent,
        Parent = sub,
    })
    create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sContainer)
    create("UIPadding", { PaddingTop = UDim.new(0, 2) }, sContainer)

    local btnAura = createToggleRow("Auto Aura (Armamento)", "AutoAura", sContainer)
    local btnQuest = createToggleRow("Auto Quest (por nível)", "AutoQuest", sContainer)
    -- Auto Kill: não pode ser desligado enquanto o Auto Farm estiver ligado
    local btnKill = createToggleRow("Auto Kill (mata NPC)", "AutoKill", sContainer, function()
        return not CFG.AutoFarm
    end)
    createToggleRow("Ataque à distância segura", "SafeDistanceAttack", sContainer)

    State.SubMenuBtns = { AutoAura = btnAura, AutoQuest = btnQuest, AutoKill = btnKill }
    syncSubMenuButtons()

    -- Altura do voo (studs acima do NPC) — voo é automático, só a altura se ajusta
    local flyHeightRow = create("Frame", {
        Size = UDim2.new(1, -4, 0, 40),
        BackgroundColor3 = C.Row,
        BorderSizePixel = 0,
        Parent = sContainer,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 6) }, flyHeightRow)
    create("TextLabel", {
        Size = UDim2.new(0, 140, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = "Altura do voo (studs):",
        TextColor3 = C.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = flyHeightRow,
    })
    local flyHeightBox = create("TextBox", {
        Size = UDim2.new(0, 70, 0, 24),
        Position = UDim2.new(1, -80, 0, 8),
        BackgroundColor3 = C.Background,
        Text = tostring(CFG.FlyHeight),
        TextColor3 = C.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        Parent = flyHeightRow,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 4) }, flyHeightBox)
    flyHeightBox.FocusLost:Connect(function()
        local v = tonumber(flyHeightBox.Text)
        if v and v > 0 then
            CFG.FlyHeight = v
        end
        flyHeightBox.Text = tostring(CFG.FlyHeight)
    end)

    -- Alcance do soco (studs)
    local hitRangeRow = create("Frame", {
        Size = UDim2.new(1, -4, 0, 40),
        BackgroundColor3 = C.Row,
        BorderSizePixel = 0,
        Parent = sContainer,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 6) }, hitRangeRow)
    create("TextLabel", {
        Size = UDim2.new(0, 140, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = "Alcance do soco (studs):",
        TextColor3 = C.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = hitRangeRow,
    })
    local hitRangeBox = create("TextButton", {
        Size = UDim2.new(0, 70, 0, 24),
        Position = UDim2.new(1, -80, 0, 8),
        BackgroundColor3 = C.Background,
        Text = tostring(CFG.HitRange),
        TextColor3 = C.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        Parent = hitRangeRow,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 4) }, hitRangeBox)
    hitRangeBox.MouseButton1Click:Connect(function()
        hitRangeBox:CaptureFocus()
    end)
    hitRangeBox.FocusLost:Connect(function()
        local v = tonumber(hitRangeBox.Text)
        if v and v > 0 then
            CFG.HitRange = v
        end
        hitRangeBox.Text = tostring(CFG.HitRange)
    end)

    -- Seletor de arma/item
    local weaponRow = create("Frame", {
        Size = UDim2.new(1, -4, 0, 40),
        BackgroundColor3 = C.Row,
        BorderSizePixel = 0,
        Parent = sContainer,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 6) }, weaponRow)
    create("TextLabel", {
        Size = UDim2.new(0, 130, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = "Arma para atacar:",
        TextColor3 = C.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = weaponRow,
    })
    local weaponBtn = create("TextButton", {
        Size = UDim2.new(1, -145, 0, 26),
        Position = UDim2.new(0, 135, 0, 7),
        BackgroundColor3 = C.Row,
        Text = CFG.Weapon and ("Arma: " .. CFG.Weapon.Name) or "Arma: Nenhuma",
        TextColor3 = C.Text,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        Parent = weaponRow,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 6) }, weaponBtn)

    local function closeDropdown()
        if State.DropFrame then
            State.DropFrame:Destroy()
            State.DropFrame = nil
        end
    end

    local function openDropdown()
        closeDropdown()
        local absBtn = weaponBtn.AbsolutePosition
        local sizeBtn = weaponBtn.AbsoluteSize
        local drop = create("Frame", {
            Size = UDim2.new(0, 200, 0, 260),
            Position = UDim2.new(0, absBtn.X, 0, absBtn.Y + sizeBtn.Y + 6),
            BackgroundColor3 = C.Panel,
            BorderSizePixel = 0,
            Parent = ScreenGui,
            ZIndex = 60,
            ClipsDescendants = true,
        })
        State.DropFrame = drop
        create("UICorner", { CornerRadius = UDim.new(0, 6) }, drop)
        create("UIStroke", { Color = C.Border, Thickness = 1 }, drop)

        local scroll = create("ScrollingFrame", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 4,
            ScrollBarImageColor3 = C.Accent,
            Parent = drop,
        })
        create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
        create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 6) }, scroll)

        local function addToolEntry(name, tool)
            local b = create("TextButton", {
                Size = UDim2.new(1, -12, 0, 24),
                BackgroundColor3 = C.Row,
                Text = name,
                TextColor3 = C.Text,
                Font = Enum.Font.Gotham,
                TextSize = 13,
                Parent = scroll,
            })
            create("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
            b.MouseButton1Click:Connect(function()
                CFG.Weapon = tool
                weaponBtn.Text = tool and ("Arma: " .. tool.Name) or "Arma: Nenhuma"
                closeDropdown()
            end)
        end

        addToolEntry("Nenhuma", nil)
        for _, t in ipairs(getBackpackTools()) do
            addToolEntry(t.Name, t)
        end
    end

    weaponBtn.MouseButton1Click:Connect(function()
        if State.DropFrame then
            closeDropdown()
        else
            openDropdown()
        end
    end)

    -- Distância de segurança
    local distRow = create("Frame", {
        Size = UDim2.new(1, -4, 0, 40),
        BackgroundColor3 = C.Row,
        BorderSizePixel = 0,
        Parent = sContainer,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 6) }, distRow)
    create("TextLabel", {
        Size = UDim2.new(0, 140, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = "Dist. segura (studs):",
        TextColor3 = C.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = distRow,
    })
    local distBox = create("TextBox", {
        Size = UDim2.new(0, 70, 0, 24),
        Position = UDim2.new(1, -80, 0, 8),
        BackgroundColor3 = C.Background,
        Text = tostring(CFG.SafeDistance),
        TextColor3 = C.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        Parent = distRow,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 4) }, distBox)
    distBox.FocusLost:Connect(function()
        local v = tonumber(distBox.Text)
        if v and v > 0 then
            CFG.SafeDistance = v
        end
        distBox.Text = tostring(CFG.SafeDistance)
    end)

    local subClose = create("TextButton", {
        Size = UDim2.new(0, 24, 0, 24),
        Position = UDim2.new(1, -30, 0, 6),
        BackgroundColor3 = C.Red,
        Text = "X",
        TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        Parent = sub,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 6) }, subClose)
    subClose.MouseButton1Click:Connect(closeSubMenu)

    -- Fecha o sub-menu se a janela principal for escondida
    local conn
    conn = MainFrame:GetPropertyChangedSignal("Visible"):Connect(function()
        if not MainFrame.Visible then
            closeSubMenu()
            closeDropdown()
            conn:Disconnect()
        end
    end)
end

arrowBtn.MouseButton1Click:Connect(function()
    if State.SubOpen then
        closeSubMenu()
    else
        openSubMenu()
    end
end)

--------------------------------------------------------------------------------
-- STATUS
--------------------------------------------------------------------------------
startThread("Status", function()
    while true do
        local n, hasTarget = 0, false
        pcall(function()
            n = #getEnemies()
            hasTarget = getNearestEnemy() ~= nil
        end)
        StatusLabel.Text = string.format(
            "Inimigos: %d | Alvo: %s | Farm: %s | Aura: %s | Quest: %s | Kill: %s",
            n,
            hasTarget and "sim" or "não",
            CFG.AutoFarm and "ON" or "OFF",
            CFG.AutoAura and "ON" or "OFF",
            CFG.AutoQuest and "ON" or "OFF",
            CFG.AutoKill and "ON" or "OFF"
        )
        task.wait(1)
    end
end)

--------------------------------------------------------------------------------
-- INICIAR LOOPS
--------------------------------------------------------------------------------
startThread("Hover", hoverLoop)
startThread("AutoFarm", autoFarmLoop)
startThread("AutoAura", autoAuraLoop)
startThread("AutoQuest", autoQuestLoop)
