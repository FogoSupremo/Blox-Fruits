-- Blox Fruits — Auto Farm + Caçador de Boss
-- Target: Roblox / Blox Fruits
-- Tema: roxo | UI móvel (PC + Mobile) | minimizar | quase tela inteira
-- Idioma: Luau (Roblox)
-- Desconhecidos de build marcados com -- FILL: <o que é> — <como obter>

-- // SERVIÇOS DO ROBLOX -------------------------------------------------------
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Camera = Workspace.CurrentCamera

-- // CONFIGURAÇÃO (valores dependem da build real do jogo) ------------------
-- Preencha estes valores após inspecionar o build do jogo (ReClass, dumper,
-- xrefs de strings, Remotes de ReplicatedStorage, etc.).

-- Pasta onde ficam os NPCs/inimigos no Workspace (ex: "Enemies", "NPCs", "Mobs")
-- Receita: abra Workspace no Explorer do executor e procure a pasta com modelos de NPC.
local CONFIG_NPC_FOLDER = nil -- FILL: nome da pasta de NPCs no Workspace — inspect Workspace children

-- Atributo ou campo que guarda o nível do NPC (ex: "Level", "Nível", "MobLevel")
-- Receita: selecione um NPC no Explorer, veja Attributes ou um IntValue dentro dele.
local CONFIG_NPC_LEVEL_FIELD = "Level" -- FILL: campo/atributo de nível do NPC

-- Range de nível aceitável para farmar (alvo ± range)
local CONFIG_LEVEL_RANGE = 5

-- Distância máxima para considerar o NPC alcançável (estudos)
local CONFIG_MAX_DISTANCE = 250

-- Remoto de ataque (se o jogo usar RemoteEvent para golpear)
-- Receita: procure Remotes em ReplicatedStorage com nomes como "Attack", "UseAbility", "Combat".
local CONFIG_ATTACK_REMOTE = nil -- FILL: nome do RemoteEvent de ataque em ReplicatedStorage

-- Nome da ferramenta de combate preferida (espada, fruto, corpo-a-corpo)
local CONFIG_COMBAT_TOOL = nil -- FILL: nome da Tool de dano na mochila/personagem

-- Detecção de Boss: padrão de nome ou pasta dos bosses
local CONFIG_BOSS_NAME_PATTERN = "Boss" -- FILL: substring do nome do boss ou pasta própria

-- Tecla/hotkey do menu (PC)
local CONFIG_MENU_KEY = Enum.KeyCode.RightShift

-- Distância de ataque aproximada (estudos do personagem até o alvo)
local CONFIG_ATTACK_DISTANCE = 12

-- // ESTADO ------------------------------------------------------------------
local State = {
    Enabled = false,
    FarmNPCs = true,
    FarmBoss = true,
    Minimized = false,
    PlayerLevel = 1,
    Target = nil,
    LastAttack = 0,
    GUI = nil,
}

-- // UTILITÁRIOS -------------------------------------------------------------
local function getCharacter()
    return LocalPlayer.Character
end

local function getHumanoidRootPart()
    local char = getCharacter()
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local char = getCharacter()
    if not char then return nil end
    return char:FindFirstChildOfClass("Humanoid")
end

local function getPlayerLevel()
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if leaderstats then
        for _, v in ipairs(leaderstats:GetChildren()) do
            local name = v.Name:lower()
            if name == "level" or name == "nível" or name == "lvl" then
                return tonumber(v.Value) or 1
            end
        end
    end
    -- fallback: atributo do player
    local lvl = LocalPlayer:GetAttribute("Level")
    if lvl then return tonumber(lvl) end
    return 1
end

local function getNPCLevel(model)
    if not model then return nil end
    local attr = model:GetAttribute(CONFIG_NPC_LEVEL_FIELD)
    if attr then return tonumber(attr) end
    local val = model:FindFirstChild(CONFIG_NPC_LEVEL_FIELD)
    if val and val:IsA("ValueBase") then return tonumber(val.Value) end
    return nil
end

local function isAlive(model)
    local h = model:FindFirstChildOfClass("Humanoid")
    return h and h.Health > 0
end

local function distanceTo(position)
    local hrp = getHumanoidRootPart()
    if not hrp or not position then return math.huge end
    return (hrp.Position - position).Magnitude
end

local function getCombatTool()
    local char = getCharacter()
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if CONFIG_COMBAT_TOOL then
        local tool = char and char:FindFirstChild(CONFIG_COMBAT_TOOL)
        if tool then return tool end
        if backpack then
            local t = backpack:FindFirstChild(CONFIG_COMBAT_TOOL)
            if t then return t end
        end
    end
    -- fallback: pega a primeira tool que pareça de combate
    for _, v in ipairs(char and char:GetChildren() or {}) do
        if v:IsA("Tool") then return v end
    end
    if backpack then
        for _, v in ipairs(backpack:GetChildren()) do
            if v:IsA("Tool") then return v end
        end
    end
    return nil
end

local function equipTool(tool)
    if not tool then return end
    local char = getCharacter()
    local humanoid = getHumanoid()
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if humanoid and backpack then
        -- tenta equipar via humanoid
        local current = char:FindFirstChildOfClass("Tool")
        if current and current ~= tool then
            humanoid:UnequipTools()
        end
        if tool.Parent == backpack then
            humanoid:EquipTool(tool)
        end
    end
end

local function fireAttackRemote(targetRoot)
    if not CONFIG_ATTACK_REMOTE then return false end
    local remote = ReplicatedStorage:FindFirstChild(CONFIG_ATTACK_REMOTE, true)
    if not remote then return false end
    -- Tenta chame comum de Blox Fruits; ajuste os argumentos conforme o build.
    local ok, err = pcall(function()
        remote:FireServer(targetRoot.Position)
    end)
    return ok
end

local function doAttack(target)
    if not target or not isAlive(target.model) then return end
    local hrp = getHumanoidRootPart()
    if not hrp then return end
    local dist = distanceTo(target.root and target.root.Position)
    if dist > CONFIG_ATTACK_DISTANCE and dist < CONFIG_MAX_DISTANCE then
        -- aproxima um pouco
        hrp.CFrame = target.root.CFrame * CFrame.new(0, 0, -CONFIG_ATTACK_DISTANCE)
    end
    local tool = getCombatTool()
    if tool then
        equipTool(tool)
        tool:Activate()
    end
    fireAttackRemote(target.root)
end

local function teleportTo(position)
    local hrp = getHumanoidRootPart()
    if not hrp or not position then return end
    hrp.CFrame = CFrame.new(position + Vector3.new(0, 4, 0))
end

-- // BUSCA DE ALVOS ----------------------------------------------------------
local function getNPCCandidates()
    local out = {}
    local folder = Workspace:FindFirstChild(CONFIG_NPC_FOLDER, true)
    if not folder then return out end
    local myLevel = getPlayerLevel()
    for _, model in ipairs(folder:GetDescendants()) do
        if model:IsA("Model") then
            local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            if root and humanoid and humanoid.Health > 0 then
                local npcLevel = getNPCLevel(model)
                if npcLevel and math.abs(npcLevel - myLevel) <= CONFIG_LEVEL_RANGE then
                    table.insert(out, {
                        model = model,
                        root = root,
                        humanoid = humanoid,
                        level = npcLevel,
                        isBoss = string.find(model.Name:lower(), CONFIG_BOSS_NAME_PATTERN:lower()) ~= nil,
                    })
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.isBoss ~= b.isBoss then return a.isBoss end
        local da = distanceTo(a.root.Position)
        local db = distanceTo(b.root.Position)
        return da < db
    end)
    return out
end

-- // MÓDULO DE FARM ----------------------------------------------------------
local Farm = {}

function Farm.start()
    State.Enabled = true
end

function Farm.stop()
    State.Enabled = false
    State.Target = nil
end

function Farm.tick()
    if not State.Enabled then return end
    if not isAlive(getCharacter()) then return end

    local now = tick()
    local candidates = getNPCCandidates()
    if #candidates == 0 then
        -- nenhum alvo na faixa: tente qualquer NPC vivo da pasta
        local folder = Workspace:FindFirstChild(CONFIG_NPC_FOLDER, true)
        if folder then
            for _, model in ipairs(folder:GetDescendants()) do
                if model:IsA("Model") then
                    local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
                    local humanoid = model:FindFirstChildOfClass("Humanoid")
                    if root and humanoid and humanoid.Health > 0 then
                        table.insert(candidates, {model = model, root = root, humanoid = humanoid, level = 0, isBoss = false})
                    end
                end
            end
        end
    end

    -- escolhe alvo: boss primeiro se habilitado, senão o mais próximo
    local target = nil
    if State.FarmBoss then
        for _, c in ipairs(candidates) do
            if c.isBoss then target = c; break end
        end
    end
    if not target and State.FarmNPCs then
        target = candidates[1]
    end

    State.Target = target
    if not target then return end

    -- teleporta perto e ataca
    local dist = distanceTo(target.root.Position)
    if dist > CONFIG_MAX_DISTANCE then
        teleportTo(target.root.Position)
    elseif dist <= CONFIG_ATTACK_DISTANCE + 4 then
        if now - State.LastAttack > 0.4 then
            doAttack(target)
            State.LastAttack = now
        end
    else
        hrp = getHumanoidRootPart()
        if hrp then
            hrp.CFrame = target.root.CFrame * CFrame.new(0, 0, -(CONFIG_ATTACK_DISTANCE + 2))
        end
    end
end

-- // DETECÇÃO DE ACESSÓRIO DO BOSS ------------------------------------------
local function notifyBossDrop(bossName)
    -- placeholder: avisa via print. Pode ser estendido para webhook/avisar no chat.
    print("[Boss] Boss derrotado: " .. tostring(bossName) .. " — verifique acessório dropado.")
end

-- // GUI (TEMA ROXO, MÓVEL, MINIMIZAR) --------------------------------------
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local Theme = {
    Background = rgb(20, 10, 30),      -- roxo escuro quase preto
    Surface = rgb(35, 20, 55),        -- roxo superfície
    Accent = rgb(156, 78, 237),       -- roxo médio vibrante
    AccentDark = rgb(120, 50, 190),
    Text = rgb(240, 240, 245),
    TextDim = rgb(170, 160, 190),
    Border = rgb(80, 40, 130),
    TabActive = rgb(70, 40, 100),
}

local function createLabel(parent, text, size, pos, dim)
    local lbl = Instance.new("TextLabel")
    lbl.Name = text
    lbl.Text = text
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = size
    lbl.TextColor3 = Theme.Text
    lbl.BackgroundTransparency = 1
    lbl.Position = pos
    lbl.Size = dim
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = parent
    return lbl
end

local function createButton(parent, text, pos, dim, onClick)
    local btn = Instance.new("TextButton")
    btn.Text = text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 16
    btn.TextColor3 = Theme.Text
    btn.BackgroundColor3 = Theme.Accent
    btn.BorderSizePixel = 0
    btn.Position = pos
    btn.Size = dim
    btn.AutoButtonColor = true
    btn.Parent = parent
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = btn
    btn.MouseButton1Click:Connect(function()
        if onClick then onClick() end
    end)
    return btn
end

local function createToggle(parent, text, pos, dim, default, onChange)
    local frame = Instance.new("Frame")
    frame.BackgroundTransparency = 1
    frame.Position = pos
    frame.Size = dim
    frame.Parent = parent

    local lbl = Instance.new("TextLabel")
    lbl.Text = text
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 16
    lbl.TextColor3 = Theme.TextDim
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim.new(1, -30)
    lbl.Position = UDim.new(0, 0, 0, 0)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = frame

    local sw = Instance.new("TextButton")
    sw.Text = default and "ON" or "OFF"
    sw.Font = Enum.Font.GothamBold
    sw.TextSize = 14
    sw.TextColor3 = Theme.Text
    sw.BackgroundColor3 = default and Theme.Accent or Theme.Surface
    sw.BorderSizePixel = 0
    sw.Position = UDim.new(1, -26)
    sw.Size = UDim.new(0, 26, 0, 22)
    sw.Parent = parent -- placed absolutely inside frame via parent below
    sw.Parent = frame
    local sc = Instance.new("UICorner")
    sc.CornerRadius = UDim.new(0, 10)
    sc.Parent = sw

    local state = default
    sw.MouseButton1Click:Connect(function()
        state = not state
        sw.Text = state and "ON" or "OFF"
        sw.BackgroundColor3 = state and Theme.Accent or Theme.Surface
        if onChange then onChange(state) end
    end)
    return sw
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BloxFruitsMenu"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Name = "Main"
MainFrame.BackgroundColor3 = Theme.Background
MainFrame.BorderSizePixel = 0
MainFrame.Position = UDim.new(0.15, 0, 0.15, 0) -- centro-ish
MainFrame.Size = UDim.new(0.7, 0, 0.72, 0)      -- quase tela inteira, não exagerado
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui

local mCorner = Instance.new("UICorner")
mCorner.CornerRadius = UDim.new(0, 12)
mCorner.Parent = MainFrame

local mStroke = Instance.new("UIStroke")
mStroke.Color = Theme.Border
mStroke.Thickness = 2
mStroke.Parent = MainFrame

-- Título / barra de arrasto
local TitleBar = Instance.new("Frame")
TitleBar.Name = "TitleBar"
TitleBar.BackgroundColor3 = Theme.Surface
TitleBar.BorderSizePixel = 0
TitleBar.Position = UDim.new(0, 0, 0, 0)
TitleBar.Size = UDim.new(1, 0, 0, 44)
TitleBar.Parent = MainFrame

local tCorner = Instance.new("UICorner")
tCorner.CornerRadius = UDim.new(0, 12)
tCorner.Parent = TitleBar
-- arredonda só topo: usar dois rects, simplificamos com corner geral + clip
local tStroke = Instance.new("UIStroke")
tStroke.Color = Theme.Border
tStroke.Thickness = 1
tStroke.Parent = TitleBar

local Title = Instance.new("TextLabel")
Title.Text = "COMBO2X — BLOX FRUITS"
Title.Font = Enum.Font.GothamBlack
Title.TextSize = 20
Title.TextColor3 = Theme.Accent
Title.BackgroundTransparency = 1
Title.Position = UDim.new(0, 14, 0, 0)
Title.Size = UDim.new(0, 300, 1, 0)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TitleBar

-- botão minimizar
local MinBtn = Instance.new("TextButton")
MinBtn.Text = "—"
MinBtn.Font = Enum.Font.GothamBlack
MinBtn.TextSize = 22
MinBtn.TextColor3 = Theme.Text
MinBtn.BackgroundColor3 = Theme.AccentDark
MinBtn.BorderSizePixel = 0
MinBtn.Position = UDim.new(1, -44, 0, 0)
MinBtn.Size = UDim.new(0, 44, 1, 0)
MinBtn.Parent = TitleBar
local mc = Instance.new("UICorner")
mc.CornerRadius = UDim.new(0, 8)
mc.Parent = MinBtn

-- botão fechar
local CloseBtn = Instance.new("TextButton")
CloseBtn.Text = "✕"
CloseBtn.Font = Enum.Font.GothamBlack
CloseBtn.TextSize = 20
CloseBtn.TextColor3 = Theme.Text
CloseBtn.BackgroundColor3 = rgb(160, 40, 50)
CloseBtn.BorderSizePixel = 0
CloseBtn.Position = UDim.new(1, -44, 0, 44)
CloseBtn.Size = UDim.new(0, 44, 0, 44)
CloseBtn.Parent = TitleBar -- reposicionado abaixo no layout real
-- ( reposicionado no layout de abas abaixo para não colidir )

-- Conteúdo (abas)
local Content = Instance.new("Frame")
Content.Name = "Content"
Content.BackgroundTransparency = 1
Content.Position = UDim.new(0, 0, 0, 56)
Content.Size = UDim.new(1, 0, 1, -56)
Content.Parent = MainFrame

-- Barra de abas (esquerda)
local TabBar = Instance.new("Frame")
TabBar.Name = "TabBar"
TabBar.BackgroundColor3 = Theme.Surface
TabBar.BorderSizePixel = 0
TabBar.Position = UDim.new(0, 0, 0, 56)
TabBar.Size = UDim.new(0, 150, 1, -56)
TabBar.Parent = MainFrame
local tc = Instance.new("UICorner")
tc.CornerRadius = UDim.new(0, 10)
tc.Parent = TabBar

local PageArea = Instance.new("Frame")
PageArea.Name = "PageArea"
PageArea.BackgroundTransparency = 1
PageArea.Position = UDim.new(0, 150, 0, 56)
PageArea.Size = UDim.new(1, -150, 1, -56)
PageArea.Parent = MainFrame

local pages = {}
local function createPage(name)
    local page = Instance.new("Frame")
    page.Name = name
    page.BackgroundTransparency = 1
    page.Size = UDim.new(1, 0, 1, 0)
    page.Visible = false
    page.Parent = PageArea
    local list = Instance.new("UIListLayout")
    list.Padding = UDim.new(0, 10)
    list.Parent = page
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 16)
    pad.PaddingTop = UDim.new(0, 14)
    pad.Parent = page
    pages[name] = page
    return page
end

local pageFarm = createPage("Farm")
local pageBoss = createPage("Boss")
local pageMisc = createPage("Misc")
local pageSet = createPage("Settings")

local function showPage(name)
    for _, p in pairs(pages) do p.Visible = false end
    pages[name].Visible = true
end

-- abas
local function makeTab(name, text)
    local btn = Instance.new("TextButton")
    btn.Text = text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 15
    btn.TextColor3 = Theme.TextDim
    btn.BackgroundColor3 = Theme.Background
    btn.BorderSizePixel = 0
    btn.Size = UDim.new(1, -16, 0, 40)
    btn.Position = UDim.new(0, 8, 0, 0)
    btn.Parent = TabBar
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = btn
    btn.MouseButton1Click:Connect(function()
        showPage(name)
        for _, b in ipairs(TabBar:GetChildren()) do
            if b:IsA("TextButton") then
                b.BackgroundColor3 = Theme.Background
                b.TextColor3 = Theme.TextDim
            end
        end
        btn.BackgroundColor3 = Theme.TabActive
        btn.TextColor3 = Theme.Text
    end)
    return btn
end

local tabs = {}
tabs.farm = makeTab("Farm", "Auto Farm")
tabs.boss = makeTab("Boss", "Boss")
tabs.misc = makeTab("Misc", "Diversos")
tabs.set = makeTab("Settings", "Ajustes")

-- layout dinâmico das abas (posiciona verticalmente)
local tabY = 14
for _, b in ipairs(TabBar:GetChildren()) do
    if b:IsA("TextButton") then
        b.Position = UDim.new(0, 8, 0, tabY)
        tabY = tabY + 50
    end
end

-- ===== PÁGINA FARM =====
createLabel(pageFarm, "Auto Farm de NPCs", 20, UDim.new(0, 0, 0, 0), UDim.new(0, 300, 0, 30))
local farmToggle = createToggle(pageFarm, "Ativar Auto Farm", UDim.new(0, 0, 0, 42), UDim.new(1, -32, 0, 30), false, function(s)
    State.FarmNPCs = s
    if s then Farm.start() else Farm.stop() end
end)
createLabel(pageFarm, "Range de nível alvo (±)", 16, UDim.new(0, 0, 0, 86), UDim.new(0, 200, 0, 24))
local lvlInput = Instance.new("TextBox")
lvlInput.Text = tostring(CONFIG_LEVEL_RANGE)
lvlInput.Font = Enum.Font.Gotham
lvlInput.TextSize = 16
lvlInput.TextColor3 = Theme.Text
lvlInput.BackgroundColor3 = Theme.Surface
lvlInput.BorderSizePixel = 0
lvlInput.Position = UDim.new(0, 0, 0, 110)
lvlInput.Size = UDim.new(0, 100, 0, 30)
lvlInput.Parent = pageFarm
local lic = Instance.new("UICorner")
lic.CornerRadius = UDim.new(0, 6)
lic.Parent = lvlInput
lvlInput.FocusLost:Connect(function()
    local v = tonumber(lvlInput.Text)
    if v then CONFIG_LEVEL_RANGE = v end
end)

-- ===== PÁGINA BOSS =====
createLabel(pageBoss, "Caçador de Boss do Nível", 20, UDim.new(0, 0, 0, 0), UDim.new(0, 300, 0, 30))
local bossToggle = createToggle(pageBoss, "Priorizar Boss do nível", UDim.new(0, 0, 0, 42), UDim.new(1, -32, 0, 30), true, function(s)
    State.FarmBoss = s
end)
createLabel(pageBoss, "Acessório do Boss: avisa no console quando dropar", 16, UDim.new(0, 0, 0, 86), UDim.new(0, 420, 0, 24))

-- ===== PÁGINA MISC =====
createLabel(pageMisc, "Diversos", 20, UDim.new(0, 0, 0, 0), UDim.new(0, 200, 0, 30))
local infJump = createToggle(pageMisc, "Inf Jump", UDim.new(0, 0, 0, 42), UDim.new(1, -32, 0, 30), false, function(s)
    State.InfJump = s
end)
local espToggle = createToggle(pageMisc, "ESP simples (caixa nos NPCs)", UDim.new(0, 0, 0, 82), UDim.new(1, -32, 0, 30), false, function(s)
    State.ESP = s
end)

-- ===== PÁGINA SETTINGS =====
createLabel(pageSet, "Ajustes", 20, UDim.new(0, 0, 0, 0), UDim.new(0, 200, 0, 30))
createLabel(pageSet, "Tecla abrir/fechar menu: RightShift", 16, UDim.new(0, 0, 0, 42), UDim.new(0, 350, 0, 24))
createLabel(pageSet, "Valores de jogo (remotos, pastas) marcados com -- FILL", 16, UDim.new(0, 0, 0, 72), UDim.new(0, 520, 0, 44))

-- repositionar CloseBtn corretamente abaixo do MinBtn
CloseBtn.Position = UDim.new(1, -44, 0, 48)
CloseBtn.Size = UDim.new(0, 44, 0, 40)

-- // ARRASTAR (PC + MOBILE) --------------------------------------------------
local dragging = false
local dragInput, mousePos, framePos

TitleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        mousePos = input.Position
        framePos = MainFrame.Position
        local conn
        conn = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
                conn:Disconnect()
            end
        end)
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - mousePos
        MainFrame.Position = UDim.new(framePos.X.Scale, framePos.X.Offset + delta.X, framePos.Y.Scale, framePos.Y.Offset + delta.Y)
    end
end)

-- // MINIMIZAR --------------------------------------------------------------
local function setMinimized(v)
    State.Minimized = v
    if v then
        Content.Visible = false
        TabBar.Visible = false
        MainFrame.Size = UDim.new(0.28, 0, 0.09, 0)
        MinBtn.Text = "+"
    else
        Content.Visible = true
        TabBar.Visible = true
        MainFrame.Size = UDim.new(0.7, 0, 0.72, 0)
        MinBtn.Text = "—"
    end
end

MinBtn.MouseButton1Click:Connect(function()
    setMinimized(not State.Minimized)
end)

CloseBtn.MouseButton1Click:Connect(function()
    ScreenGui:Destroy()
    Farm.stop()
end)

-- // TECLA ABRIR/FECHAR ------------------------------------------------------
UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if input.KeyCode == CONFIG_MENU_KEY then
        MainFrame.Visible = not MainFrame.Visible
    end
end)

-- // LOOP PRINCIPAL ----------------------------------------------------------
RunService.Heartbeat:Connect(function()
    if State.Enabled then
        Farm.tick()
    end
end)

-- inf jump simples
UserInputService.JumpRequest:Connect(function()
    if State.InfJump then
        local hum = getHumanoid()
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

-- inícia
showPage("Farm")
tabs.farm.BackgroundColor3 = Theme.TabActive
tabs.farm.TextColor3 = Theme.Text

State.PlayerLevel = getPlayerLevel()

print("[Combo2X] Blox Fruits Auto Farm carregado. Preencha os marcadores -- FILL antes de usar.")
