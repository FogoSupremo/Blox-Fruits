--[[
╔═════════════════════════════════════════════════════════════════════╗
║  Blox Fruits — Auto Farm Suite (abas Dwac Hub)                    ║
║  Linguagem: Luau (Roblox)                                         ║
║  Runtime: executor de Roblox                                      ║
║  Alvo: Blox Fruits                                                ║
║                                                                   ║
║  Recursos:                                                        ║
║   • Auto Farm com sub-menu móvel (seta ao lado da opção)          ║
║   • Voo automático acima do NPC (sem toggle de voo)               ║
║   • Alcance de soco aumentado (HitRange)                          ║
║   • Auto Aura (Armamento) — avisa e desliga sozinho se não houver ║
║   • Auto Quest por nível (liga sozinho com o Auto Farm)           ║
║   • Auto Kill — ataca o NPC com o item selecionado (não desliga)  ║
║   • Abas com funções do Dwac Hub: Combate, Itens, Player, Servidor║
╚═════════════════════════════════════════════════════════════════════╝

Valores marcados com "-- FILL:" dependem da build atual do jogo e
devem ser preenchidos antes de usar. Instruções no README.md.
--]]

--------------------------------------------------------------------------------
-- SERVIÇOS
--------------------------------------------------------------------------------
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    local signal = Players:GetPropertyChangedSignal("LocalPlayer")
    while not LocalPlayer do
        signal:Wait()
        LocalPlayer = Players.LocalPlayer
    end
end

--------------------------------------------------------------------------------
-- REMOTES DO JOGO (estilo Dwac Hub)
--------------------------------------------------------------------------------
local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")
local CommF_ = ReplicatedStorage.Remotes:WaitForChild("CommF_")
local Register_Attack = Net:WaitForChild("RE/RegisterAttack")
local Register_Hit = Net:WaitForChild("RE/RegisterHit")
local Quests = require(ReplicatedStorage:WaitForChild("Quests"))
local GuideModule = require(ReplicatedStorage:WaitForChild("GuideModule"))

-- Função SendHitsToServer (combat thread) — estilo Dwac Hub
local function FastAttack_GetSendHits()
    if not getsenv then return nil end
    local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts")
    if not playerScripts then return nil end
    for _, s in ipairs(playerScripts:GetChildren()) do
        if s:IsA("LocalScript") then
            local ok, env = pcall(getsenv, s)
            if ok and env and env._G and env._G.SendHitsToServer then
                return env._G.SendHitsToServer
            end
        end
    end
    return nil
end

local FastAttack_combatThread = false
pcall(function()
    FastAttack_combatThread = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Flags")).COMBAT_REMOTE_THREAD or false
end)
local FastAttack_sendHits = nil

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
    -- FILL: nome da pasta que guarda os modelos de NPC. Típico: "Enemies".
    EnemiesFolderName = "Enemies",
    -- Distância máxima para considerar um inimigo elegível ao farme
    MaxTargetDistance = 500,
    -- Altura em studs acima do NPC quando voando (voo é automático, sem toggle)
    FlyHeight = 30,
    -- Alcance do soco: distância horizontal mantida do NPC ao atacar
    HitRange = 30,
    -- Distância de segurança alternativa (studs)
    SafeDistance = 28,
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
    -- Novas funções (abas Dwac Hub)
    FastAttack = false,
    KillAura = false,
    AutoBuso = false,
    AutoChest = false,
    AutoMaterial = false,
    SelectMaterial = "",
    AutoBoss = false,
    SelectBoss = "",
    AutoStats = false,
    SelectStats = "Melee",
    WalkSpeed = false,
    WalkSpeedValue = 150,
    VisionHaki = false,
}

-- Chefes (posições extraídas da referência Dwac Hub)
-- FILL: ajustar posições se a build do jogo tiver mapas diferentes.
CFG.Bosses = {
    { name = "The Gorilla King",   position = CFrame.new(-1128, 6, -451),   level = 20 },
    { name = "Chef",               position = CFrame.new(-1131, 14, 4080),  level = 55 },
    { name = "Yeti",               position = CFrame.new(1185, 106, -1518), level = 105 },
    { name = "Vice Admiral",       position = CFrame.new(-4807, 21, 4360),  level = 130 },
    { name = "Swan",               position = CFrame.new(5230, 4, 749),     level = 240 },
    { name = "Magma Admiral",      position = CFrame.new(-5694, 18, 8735),  level = 350 },
    { name = "Fishman Lord",       position = CFrame.new(61350, 31, 1095),  level = 425 },
    { name = "Wysper",             position = CFrame.new(-7927, 5551, -637), level = 500 },
    { name = "Thunder God",        position = CFrame.new(-7751, 5607, -2315), level = 575 },
    { name = "Cyborg",             position = CFrame.new(6138, 10, 3939),   level = 675 },
    { name = "Diamond",            position = CFrame.new(-1569, 199, -31),  level = 750 },
    { name = "Jeremy",             position = CFrame.new(2316, 449, 787),   level = 850 },
    { name = "Orbitus",            position = CFrame.new(-2086, 73, -4208), level = 925 },
    { name = "Smoke Admiral",      position = CFrame.new(-5078, 24, -5352), level = 1150 },
    { name = "Awakened Ice Admiral", position = CFrame.new(6473, 297, -6944), level = 1400 },
    { name = "Tide Keeper",        position = CFrame.new(-3711, 77, -11469), level = 1475 },
    { name = "Stone",              position = CFrame.new(-1049, 40, 6791),  level = 1550 },
    { name = "Hydra Leader",       position = CFrame.new(5836, 1019, -83),  level = 1675 },
    { name = "Kilo Admiral",       position = CFrame.new(2904, 509, -7349), level = 1750 },
    { name = "Captain Elephant",   position = CFrame.new(-13393, 319, -8423), level = 1875 },
    { name = "Beautiful Pirate",   position = CFrame.new(5370, 22, -89),    level = 1950 },
    { name = "Cake Queen",         position = CFrame.new(-710, 382, -11150), level = 2175 },
    { name = "Longma",             position = CFrame.new(-10218, 333, -9444), level = nil, noQuest = true },
}

-- Material -> mobs (estilo Dwac Hub SelectMaterial)
CFG.MaterialMobs = {
    ["Angel Swings"] = { "Shanda", "Royal Squad", "Royal Soldier", "Wysper", "Thunder God" },
    ["Leather"] = { "Brute", "Pirate" },
    ["Scrap Metal"] = { "Brute", "Pirate" },
    ["Magma Ore"] = { "Military Soldier", "Military Spy", "Magma Admiral" },
    ["Fish Tail"] = { "Fishman Warrior", "Fishman Commando", "Fishman Lord" },
    ["Ectoplasm"] = { "Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer" },
    ["Mystic Droplet"] = { "Sea Soldier", "Water Fighter" },
    ["Radioactive Material"] = { "Factory Staff" },
    ["Vampire Fang"] = { "Vampire" },
    ["Conjured Cocoa"] = { "Chocolate Bar Battler", "Cocoa Warrior" },
    ["Dragon Scale"] = { "Dragon Crew Archer", "Dragon Crew Warrior" },
    ["Gunpowder"] = { "Pistol Billionaire" },
    ["Mini Tusk"] = { "Mythological Pirate" },
}

--------------------------------------------------------------------------------
-- ESTADO
--------------------------------------------------------------------------------
local State = {
    Threads = {},
    SubMenu = nil,
    SubOpen = false,
    DropFrame = nil,
    HoverTarget = nil,
    HoverDir = Vector3.new(1, 0, 0),
    SubMenuBtns = {},
    TabButtons = {},
    TabContents = {},
    ActiveTab = 1,
    WalkSpeedConn = nil,
    VisionOld = nil,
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
    local data = LocalPlayer:FindFirstChild("Data")
    if data then
        local lvl = data:FindFirstChild("Level")
        if lvl then return tonumber(lvl.Value) end
    end
    -- FILL: algumas builds guardam o nível em Playergui, Attributes ou via remote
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
-- a tool equipada) e dispara os remotos de ataque (estilo Dwac Hub) para
-- garantir que o golpe bata mesmo à distância.
local function attackWith(tool)
    if not tool then return end
    local hrp = getHRP()
    local enemy = State.HoverTarget
    local root = enemy and enemy:FindFirstChild("HumanoidRootPart")
    pcall(function()
        tool:Activate()
    end)
    local lcr = tool:FindFirstChild("LeftClickRemote")
    if lcr and root and hrp then
        pcall(function()
            lcr:FireServer((root.Position - hrp.Position).Unit, 1)
        end)
    end
    pcall(function()
        Register_Attack:FireServer(0)
    end)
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
    -- Exemplo: return LocalPlayer.Character:GetAttribute("BusoEnabled") == true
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

local function enableBuso()
    pcall(function()
        CommF_:InvokeServer("Buso")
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
                        task.wait()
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

-- Fast Attack (estilo Dwac Hub): golpe rápido com remotos de ataque/hit
local function fastAttackLoop()
    while true do
        if CFG.FastAttack then
            pcall(function()
                local char = LocalPlayer.Character
                if not char then return end
                local hum = char:FindFirstChildOfClass("Humanoid")
                if not hum or hum.Health <= 0 then return end
                local root = char:FindFirstChild("HumanoidRootPart")
                if not root then return end
                local tool
                for _, c in ipairs(char:GetChildren()) do
                    if c:IsA("Tool") then tool = c; break end
                end
                if not tool then return end
                local hitData = {}
                local primaryPart
                local lists = { Workspace:FindFirstChild("Enemies"), Workspace:FindFirstChild("Characters") }
                for _, list in ipairs(lists) do
                    if list then
                        for _, e in ipairs(list:GetChildren()) do
                            if e ~= char and not e:GetAttribute("IsBoat") then
                                local ehum = e:FindFirstChildOfClass("Humanoid")
                                local ebody = e:FindFirstChild("Head") or e.PrimaryPart
                                if ehum and ehum.Health > 0 and ebody and (ebody.Position - root.Position).Magnitude <= 80 then
                                    local part = e:FindFirstChild("RightLowerArm") or e.PrimaryPart
                                    if part then
                                        table.insert(hitData, { e, part })
                                        primaryPart = part
                                    end
                                end
                            end
                        end
                    end
                end
                if #hitData == 0 or not primaryPart then return end
                local lcr = tool:FindFirstChild("LeftClickRemote")
                if lcr then
                    pcall(function()
                        lcr:FireServer((primaryPart.Position - root.Position).Unit, 1)
                    end)
                end
                Register_Attack:FireServer(0)
                if FastAttack_combatThread then
                    if FastAttack_sendHits == nil then
                        FastAttack_sendHits = FastAttack_GetSendHits()
                    end
                    if FastAttack_sendHits then
                        FastAttack_sendHits(primaryPart, hitData)
                    else
                        Register_Hit:FireServer(primaryPart, hitData)
                    end
                else
                    Register_Hit:FireServer(primaryPart, hitData)
                end
            end)
            task.wait(0.05)
        else
            task.wait(0.2)
        end
    end
end

-- Kill Aura (estilo Dwac Hub): mata o NPC mais próximo usando item selecionado
local function killAuraLoop()
    while true do
        if CFG.KillAura then
            local enemy = getNearestEnemy()
            if enemy then
                local root = enemy:FindFirstChild("HumanoidRootPart")
                local hum = enemy:FindFirstChildOfClass("Humanoid")
                local myHrp = getHRP()
                if root and hum and hum.Health > 0 and myHrp then
                    enableBuso()
                    local tool = CFG.Weapon or getEquippedTool()
                    if tool then
                        equipTool(tool)
                        task.wait()
                        attackWith(tool)
                    end
                    myHrp.CFrame = safePosition(root, CFG.HitRange, Vector3.new(1, 0, 0))
                end
            end
            task.wait(CFG.AttackInterval)
        else
            task.wait(0.2)
        end
    end
end

-- Auto Buso (estilo Dwac Hub): ativa Armamento continuamente
local function autoBusoLoop()
    while true do
        if CFG.AutoBuso then
            enableBuso()
            task.wait(2)
        else
            task.wait(0.2)
        end
    end
end

-- WalkSpeed
local function applyWalkSpeed()
    local char = getCharacter()
    local hum = getHumanoid()
    if hum and CFG.WalkSpeed then
        hum.WalkSpeed = CFG.WalkSpeedValue
    end
end

-- Auto Stats (estilo Dwac Hub)
local function autoStatsLoop()
    while true do
        if CFG.AutoStats and CFG.SelectStats ~= "" then
            pcall(function()
                CommF_:InvokeServer("AddPoint", CFG.SelectStats, 999)
            end)
            task.wait(0.5)
        else
            task.wait(0.2)
        end
    end
end

-- Auto Chest (estilo Dwac Hub)
local function getChest()
    local distance = math.huge
    local a = nil
    local Chest = game:GetService("CollectionService"):GetTagged("_ChestTagged")
    local hrp = getHRP()
    if not hrp then return nil end
    for i = 1, #Chest do
        local c = Chest[i]
        if c.Parent and c:FindFirstChild("TouchInterest") and not c:GetAttribute("IsDisabled") then
            local dist = (c:GetPivot().Position - hrp.Position).Magnitude
            if dist <= distance then
                distance = dist
                a = c
            end
        end
    end
    return a
end

local function autoChestLoop()
    while true do
        if CFG.AutoChest then
            local v = getChest()
            if v then
                local myHrp = getHRP()
                if myHrp then
                    myHrp.CFrame = v:GetPivot()
                    if (v:GetPivot().Position - myHrp.Position).Magnitude <= 10 then
                        pcall(function()
                            firetouchinterest(v, LocalPlayer.Character.HumanoidRootPart, 0)
                            firetouchinterest(v, LocalPlayer.Character.HumanoidRootPart, 1)
                        end)
                    end
                end
            end
            task.wait(0.5)
        else
            task.wait(0.2)
        end
    end
end

-- Auto Material (estilo Dwac Hub)
local function autoMaterialLoop()
    while true do
        if CFG.AutoMaterial and CFG.SelectMaterial ~= "" then
            local mobs = CFG.MaterialMobs[CFG.SelectMaterial]
            if mobs then
                local target = nil
                for _, enemy in ipairs(getEnemies()) do
                    local name = enemy.Name
                    local hum = enemy:FindFirstChildOfClass("Humanoid")
                    local root = enemy:FindFirstChild("HumanoidRootPart")
                    if hum and root and hum.Health > 0 then
                        for _, m in ipairs(mobs) do
                            if name == m then
                                target = enemy
                                break
                            end
                        end
                    end
                    if target then break end
                end
                if target then
                    local root = target:FindFirstChild("HumanoidRootPart")
                    local hum = target:FindFirstChildOfClass("Humanoid")
                    local myHrp = getHRP()
                    if root and hum and hum.Health > 0 and myHrp then
                        enableBuso()
                        local tool = CFG.Weapon or getEquippedTool()
                        if tool then
                            equipTool(tool)
                            task.wait()
                            attackWith(tool)
                        end
                        myHrp.CFrame = safePosition(root, CFG.HitRange, Vector3.new(1, 0, 0))
                    end
                end
            end
            task.wait(CFG.AttackInterval)
        else
            task.wait(0.2)
        end
    end
end

-- Auto Boss (estilo Dwac Hub)
local function autoBossLoop()
    while true do
        if CFG.AutoBoss and CFG.SelectBoss ~= "" then
            local bossData = nil
            for _, b in ipairs(CFG.Bosses) do
                if b.name == CFG.SelectBoss then
                    bossData = b
                    break
                end
            end
            if bossData and bossData.position then
                local target = nil
                for _, enemy in ipairs(getEnemies()) do
                    if enemy.Name == bossData.name then
                        local hum = enemy:FindFirstChildOfClass("Humanoid")
                        if hum and hum.Health > 0 then
                            target = enemy
                            break
                        end
                    end
                end
                local myHrp = getHRP()
                if target then
                    local root = target:FindFirstChild("HumanoidRootPart")
                    local hum = target:FindFirstChildOfClass("Humanoid")
                    if root and hum and hum.Health > 0 and myHrp then
                        enableBuso()
                        local tool = CFG.Weapon or getEquippedTool()
                        if tool then
                            equipTool(tool)
                            task.wait()
                            attackWith(tool)
                        end
                        myHrp.CFrame = safePosition(root, CFG.HitRange, Vector3.new(1, 0, 0))
                    end
                elseif myHrp then
                    myHrp.CFrame = bossData.position
                end
            end
            task.wait(CFG.AttackInterval)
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

-- Janela principal (menu mantido igual)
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

-- Container de opções (Auto Farm master fica sempre visível)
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

-- Cria uma linha de entrada numérica (TextBox)
local function createNumberRow(text, field, parent, minVal)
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
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })

    local box = create("TextBox", {
        Size = UDim2.new(0, 70, 0, 24),
        Position = UDim2.new(1, -80, 0, 8),
        BackgroundColor3 = C.Background,
        Text = tostring(CFG[field]),
        TextColor3 = C.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        Parent = row,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 4) }, box)
    box.FocusLost:Connect(function()
        local v = tonumber(box.Text)
        local m = minVal or 0
        if v and v >= m then
            CFG[field] = v
        end
        box.Text = tostring(CFG[field])
    end)
    return box
end

-- Cria um dropdown simples (botão que lista opções ao clicar)
local function createDropdownRow(text, field, values, parent)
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
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })

    local btn = create("TextButton", {
        Size = UDim2.new(1, -110, 0, 26),
        Position = UDim2.new(1, -105, 0, 7),
        BackgroundColor3 = C.Background,
        Text = CFG[field] ~= "" and CFG[field] or values[1],
        TextColor3 = C.Text,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        Parent = row,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 4) }, btn)

    local function closeDropdown()
        if State.DropFrame then
            State.DropFrame:Destroy()
            State.DropFrame = nil
        end
    end

    local function openDropdown()
        closeDropdown()
        local absBtn = btn.AbsolutePosition
        local sizeBtn = btn.AbsoluteSize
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

        for _, val in ipairs(values) do
            local b = create("TextButton", {
                Size = UDim2.new(1, -12, 0, 24),
                BackgroundColor3 = C.Row,
                Text = val,
                TextColor3 = C.Text,
                Font = Enum.Font.Gotham,
                TextSize = 13,
                Parent = scroll,
            })
            create("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
            b.MouseButton1Click:Connect(function()
                CFG[field] = val
                btn.Text = val
                closeDropdown()
            end)
        end
    end

    btn.MouseButton1Click:Connect(function()
        if State.DropFrame then
            closeDropdown()
        else
            openDropdown()
        end
    end)
    return btn
end

-- Cria um botão simples
local function createButtonRow(text, callback, parent)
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
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = row,
    })

    local btn = create("TextButton", {
        Size = UDim2.new(1, -110, 0, 26),
        Position = UDim2.new(1, -105, 0, 7),
        BackgroundColor3 = C.Accent,
        Text = "Executar",
        TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        Parent = row,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 4) }, btn)
    btn.MouseButton1Click:Connect(callback)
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
        CFG.AutoBuso = false
        notify("Auto Farm desligado.", C.TextDim)
    end
end)

-- ---------- Sub-menu (abre ao clicar na seta; é móvel; tem abas) ----------
local function closeSubMenu()
    if State.SubMenu then
        State.SubMenu:Destroy()
        State.SubMenu = nil
    end
    State.SubOpen = false
    arrowBtn.Text = "▶"
    State.SubMenuBtns = {}
    State.TabButtons = {}
    State.TabContents = {}
    State.ActiveTab = 1
end

local function openSubMenu()
    closeSubMenu()
    State.SubOpen = true
    arrowBtn.Text = "▼"

    local abs = MainFrame.AbsolutePosition
    local size = MainFrame.AbsoluteSize
    local sub = create("Frame", {
        Name = "SubMenu",
        Size = UDim2.new(0, 300, 0, 420),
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

    -- Barra de abas
    local tabBar = create("Frame", {
        Size = UDim2.new(1, -10, 0, 26),
        Position = UDim2.new(0, 5, 0, 30),
        BackgroundTransparency = 1,
        Parent = sub,
    })
    create("UIListLayout", { Padding = UDim.new(0, 4), FillDirection = Enum.FillDirection.Horizontal }, tabBar)

    local tabContainer = create("Frame", {
        Size = UDim2.new(1, -10, 1, -62),
        Position = UDim2.new(0, 5, 0, 60),
        BackgroundTransparency = 1,
        Parent = sub,
    })

    local tabs = {
        { name = "Farm",    fn = function() buildFarmTab(tabContainer) end },
        { name = "Combate", fn = function() buildCombatTab(tabContainer) end },
        { name = "Itens",   fn = function() buildItemsTab(tabContainer) end },
        { name = "Player",  fn = function() buildPlayerTab(tabContainer) end },
        { name = "Servidor",fn = function() buildServerTab(tabContainer) end },
    }

    local contents = {}
    for i, t in ipairs(tabs) do
        local content = create("ScrollingFrame", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 4,
            ScrollBarImageColor3 = C.Accent,
            Visible = i == 1,
            Parent = tabContainer,
        })
        create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, content)
        create("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4) }, content)
        contents[i] = content
    end

    local function showTab(index)
        State.ActiveTab = index
        for i, btn in ipairs(State.TabButtons) do
            if i == index then
                btn.BackgroundColor3 = C.Accent
                btn.Text = "■ " .. tabs[i].name
            else
                btn.BackgroundColor3 = C.Row
                btn.Text = tabs[i].name
            end
        end
        for i, content in ipairs(contents) do
            content.Visible = i == index
        end
    end

    for i, t in ipairs(tabs) do
        local b = create("TextButton", {
            Size = UDim2.new(0, 58, 1, 0),
            BackgroundColor3 = (i == 1) and C.Accent or C.Row,
            Text = (i == 1) and ("■ " .. t.name) or t.name,
            TextColor3 = Color3.new(1, 1, 1),
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            Parent = tabBar,
        })
        create("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
        State.TabButtons[i] = b
        b.MouseButton1Click:Connect(function()
            showTab(i)
            t.fn()
        end)
    end

    -- Inicializa a aba 1 (Farm)
    tabs[1].fn()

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
-- CONSTRUTORES DE ABA
--------------------------------------------------------------------------------

-- Aba Farm (opções originais do Auto Farm)
local function buildFarmTab(content)
    -- limpa
    for _, c in ipairs(content:GetChildren()) do
        if c:IsA("GuiObject") and c ~= content:FindFirstChildOfClass("UIListLayout") and c ~= content:FindFirstChildOfClass("UIPadding") then
            c:Destroy()
        end
    end

    local btnAura = createToggleRow("Auto Aura (Armamento)", "AutoAura", content)
    local btnQuest = createToggleRow("Auto Quest (por nível)", "AutoQuest", content)
    local btnKill = createToggleRow("Auto Kill (mata NPC)", "AutoKill", content, function()
        return not CFG.AutoFarm
    end)
    createToggleRow("Ataque à distância segura", "SafeDistanceAttack", content)

    createNumberRow("Altura do voo (studs)", "FlyHeight", content, 1)
    createNumberRow("Alcance do soco (studs)", "HitRange", content, 1)
    createNumberRow("Dist. segura (studs)", "SafeDistance", content, 1)

    -- Seletor de arma/item
    local weaponRow = create("Frame", {
        Size = UDim2.new(1, -4, 0, 40),
        BackgroundColor3 = C.Row,
        BorderSizePixel = 0,
        Parent = content,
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

    State.SubMenuBtns = { AutoAura = btnAura, AutoQuest = btnQuest, AutoKill = btnKill }
    syncSubMenuButtons()
end

-- Aba Combate (Funções Dwac Hub: Fast Attack, Kill Aura, Auto Buso)
local function buildCombatTab(content)
    for _, c in ipairs(content:GetChildren()) do
        if c:IsA("GuiObject") and c ~= content:FindFirstChildOfClass("UIListLayout") and c ~= content:FindFirstChildOfClass("UIPadding") then
            c:Destroy()
        end
    end

    createToggleRow("Fast Attack (golpe rápido)", "FastAttack", content)
    createToggleRow("Kill Aura (mobs próximos)", "KillAura", content)
    createToggleRow("Auto Buso (Armamento)", "AutoBuso", content)

    create("TextLabel", {
        Size = UDim2.new(1, -10, 0, 16),
        BackgroundTransparency = 1,
        Text = "Estilo Dwac Hub: LeftClickRemote + Register_Attack/Register_Hit",
        TextColor3 = C.TextDim,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = content,
    })
end

-- Aba Itens (Funções Dwac Hub: Auto Chest, Auto Material, Auto Boss)
local function buildItemsTab(content)
    for _, c in ipairs(content:GetChildren()) do
        if c:IsA("GuiObject") and c ~= content:FindFirstChildOfClass("UIListLayout") and c ~= content:FindFirstChildOfClass("UIPadding") then
            c:Destroy()
        end
    end

    createToggleRow("Auto Chest", "AutoChest", content)

    local matValues = {}
    for k, _ in pairs(CFG.MaterialMobs) do
        table.insert(matValues, k)
    end
    table.sort(matValues)
    createDropdownRow("Material para farmar", "SelectMaterial", matValues, content)
    createToggleRow("Auto Material", "AutoMaterial", content)

    local bossValues = {}
    for _, b in ipairs(CFG.Bosses) do
        table.insert(bossValues, b.name)
    end
    createDropdownRow("Chefe para matar", "SelectBoss", bossValues, content)
    createToggleRow("Auto Boss", "AutoBoss", content)
end

-- Aba Player (Funções Dwac Hub: WalkSpeed, Visão, Stats, Teleport marés)
local function buildPlayerTab(content)
    for _, c in ipairs(content:GetChildren()) do
        if c:IsA("GuiObject") and c ~= content:FindFirstChildOfClass("UIListLayout") and c ~= content:FindFirstChildOfClass("UIPadding") then
            c:Destroy()
        end
    end

    createToggleRow("WalkSpeed", "WalkSpeed", content)
    createNumberRow("Velocidade (studs/s)", "WalkSpeedValue", content, 1)
    createToggleRow("Visão do Haki (Infinity Range)", "VisionHaki", content)
    createToggleRow("Auto Stats", "AutoStats", content)
    createDropdownRow("Estatística", "SelectStats", { "Melee", "Defense", "Gun", "Demon Fruit" }, content)

    create("TextLabel", {
        Size = UDim2.new(1, -10, 0, 16),
        BackgroundTransparency = 1,
        Text = "Teleporte por maré:",
        TextColor3 = C.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = content,
    })
    createButtonRow("Teleport Sea 1 (Main)", function()
        pcall(function() CommF_:InvokeServer("TravelMain") end)
    end, content)
    createButtonRow("Teleport Sea 2 (Dressrosa)", function()
        pcall(function() CommF_:InvokeServer("TravelDressrosa") end)
    end, content)
    createButtonRow("Teleport Sea 3 (Zou)", function()
        pcall(function() CommF_:InvokeServer("TravelZou") end)
    end, content)
end

-- Aba Servidor (Funções Dwac Hub: Resgatar códigos, Server hop)
local function buildServerTab(content)
    for _, c in ipairs(content:GetChildren()) do
        if c:IsA("GuiObject") and c ~= content:FindFirstChildOfClass("UIListLayout") and c ~= content:FindFirstChildOfClass("UIPadding") then
            c:Destroy()
        end
    end

    createButtonRow("Resgatar Todos os Códigos", function()
        local Codes = {
            "BANEXPLOIT", "NOMOREHACK", "WildDares", "BossBuild", "GetPranked",
            "EARN_FRUITS", "SUB2GAMERROBOT_RESET1", "KITT_RESET", "Bignews", "CHANDLER",
            "Fudd10", "fudd10_v2", "Sub2UncleKizaru", "FIGHT4FRUIT", "kittgaming",
            "TRIPLEABUSE", "Sub2CaptainMaui", "Sub2Fer999", "Enyu_is_Pro", "Magicbus",
            "JCWK", "Starcodeheo", "Bluxxy", "SUB2GAMERROBOT_EXP1", "Sub2NoobMaster123",
            "Sub2Daigrock", "Axiore", "TantaiGaming", "StrawHatMaine", "Sub2OfficialNoobie",
            "TheGreatAce", "JULYUPDATE_RESET", "ADMINHACKED", "SEATROLLING", "24NOADMIN",
            "ADMIN_TROLL", "NEWTROLL", "SECRET_ADMIN", "staffbattle", "NOEXPLOIT",
            "NOOB2ADMIN", "CODESLIDE", "fruitconcepts", "krazydares"
        }
        for _, v in ipairs(Codes) do
            pcall(function()
                ReplicatedStorage.Remotes.Redeem:InvokeServer(v)
            end)
        end
        notify("Códigos resgatados.", C.Green)
    end, content)

    createButtonRow("Hop Server (jogadores baixos)", function()
        pcall(function()
            local decodeurl = HttpService:JSONDecode(game:HttpGet(
                "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
            for i, v in pairs(decodeurl.data) do
                if v.playing and tonumber(v.playing) <= 4 and v.id ~= game.JobId then
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, tostring(v.id), LocalPlayer)
                end
            end
        end)
    end, content)

    create("TextLabel", {
        Size = UDim2.new(1, -10, 0, 16),
        BackgroundTransparency = 1,
        Text = "Estilo Dwac Hub: remotes CommF_, Redeem e TeleportService",
        TextColor3 = C.TextDim,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = content,
    })
end

--------------------------------------------------------------------------------
-- LOOPS AUXILIARES (WalkSpeed, Visão do Haki)
--------------------------------------------------------------------------------
local function walkSpeedLoop()
    while true do
        if CFG.WalkSpeed then
            applyWalkSpeed()
        end
        task.wait(0.05)
    end
end

local function visionHakiLoop()
    while true do
        if CFG.VisionHaki then
            if State.VisionOld == nil then
                local p = LocalPlayer:FindFirstChild("VisionRadius")
                if p then State.VisionOld = p.Value end
            end
            local vr = LocalPlayer:FindFirstChild("VisionRadius")
            if vr then
                vr.Value = math.huge
            end
        else
            if State.VisionOld ~= nil then
                local vr = LocalPlayer:FindFirstChild("VisionRadius")
                if vr then vr.Value = State.VisionOld end
                State.VisionOld = nil
            end
        end
        task.wait(0.5)
    end
end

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
            "Inimigos: %d | Alvo: %s | Farm: %s | Aura: %s | Quest: %s | Kill: %s | FastAtk: %s",
            n,
            hasTarget and "sim" or "não",
            CFG.AutoFarm and "ON" or "OFF",
            CFG.AutoAura and "ON" or "OFF",
            CFG.AutoQuest and "ON" or "OFF",
            CFG.AutoKill and "ON" or "OFF",
            CFG.FastAttack and "ON" or "OFF"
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
startThread("FastAttack", fastAttackLoop)
startThread("KillAura", killAuraLoop)
startThread("AutoBuso", autoBusoLoop)
startThread("WalkSpeed", walkSpeedLoop)
startThread("VisionHaki", visionHakiLoop)
startThread("AutoStats", autoStatsLoop)
startThread("AutoChest", autoChestLoop)
startThread("AutoMaterial", autoMaterialLoop)
startThread("AutoBoss", autoBossLoop)
