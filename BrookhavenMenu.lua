--[[
    Brookhaven Menu | Luau (Roblox LocalScript)
    Tema roxo, menu completo, minimização móvel, copiar personagem de outro player e funções extras.
    Injetar como LocalScript no PlayerGui / StarterPlayerScripts via executor.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ====================== TEMA (ROXO) ======================
local C = {
    bg        = Color3.fromRGB(18, 8, 32),
    panel     = Color3.fromRGB(26, 12, 46),
    accent    = Color3.fromRGB(156, 78, 255),
    accentD   = Color3.fromRGB(118, 58, 192),
    text      = Color3.fromRGB(245, 238, 255),
    textDim   = Color3.fromRGB(178, 160, 212),
    border    = Color3.fromRGB(94, 44, 164),
    btn       = Color3.fromRGB(42, 22, 72),
    btnHover  = Color3.fromRGB(58, 30, 96),
    on        = Color3.fromRGB(156, 78, 255),
    off       = Color3.fromRGB(68, 32, 90),
}

-- ====================== ESTADO ======================
local S = {
    open     = true,
    mini     = false,
    fly      = false,
    noclip   = false,
    infjump  = false,
    esp      = false,
    speed    = false,
    jumppow  = false,
    walkspeed= 16,
    jumpowv  = 50,
    flyspeed = 40,
    flying   = false,
    bodyVel  = nil,
    bodyGyro = nil,
}
local Conns = {}

-- ====================== HELPERS ======================
local function tween(obj, props, t)
    TweenService:Create(obj, TweenInfo.new(t or 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function inst(type, props, parent)
    local o = Instance.new(type)
    for k, v in pairs(props or {}) do
        o[k] = v
    end
    if parent then o.Parent = parent end
    return o
end

-- ====================== GUI ======================
local ScreenGui = inst("ScreenGui", {
    Name = "BrookhavenMenu",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, PlayerGui)

local Main = inst("Frame", {
    Name = "Main",
    Size = UDim2.new(0, 560, 0, 400),
    Position = UDim2.new(0.5, -280, 0.5, -200),
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    Active = true,
    Visible = true,
}, ScreenGui)
inst("UICorner", {CornerRadius = UDim.new(0, 14)}, Main)
inst("UIStroke", {Color = C.border, Thickness = 2}, Main)

-- Título
local Title = inst("TextLabel", {
    Name = "Title",
    Size = UDim2.new(1, -90, 0, 30),
    Position = UDim2.new(0, 16, 0, 8),
    BackgroundTransparency = 1,
    Text = "Brookhaven Menu",
    TextColor3 = C.text,
    Font = Enum.Font.GothamBold,
    TextSize = 20,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Main)

-- Botões barra de título
local CloseBtn = inst("TextButton", {
    Name = "Close",
    Size = UDim2.new(0, 30, 0, 30),
    Position = UDim2.new(1, -38, 0, 8),
    BackgroundColor3 = C.btn,
    Text = "X",
    TextColor3 = C.text,
    Font = Enum.Font.GothamBold,
    TextSize = 18,
}, Main)
inst("UICorner", {CornerRadius = UDim.new(0, 8)}, CloseBtn)

local MiniBtn = inst("TextButton", {
    Name = "Minimize",
    Size = UDim2.new(0, 30, 0, 30),
    Position = UDim2.new(1, -74, 0, 8),
    BackgroundColor3 = C.btn,
    Text = "–",
    TextColor3 = C.text,
    Font = Enum.Font.GothamBold,
    TextSize = 20,
}, Main)
inst("UICorner", {CornerRadius = UDim.new(0, 8)}, MiniBtn)

-- Abas
local TabsBar = inst("Frame", {
    Name = "TabsBar",
    Size = UDim2.new(1, -20, 0, 32),
    Position = UDim2.new(0, 10, 0, 48),
    BackgroundTransparency = 1,
}, Main)
inst("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Left,
    Padding = UDim.new(0, 6),
}, TabsBar)

local Content = inst("Frame", {
    Name = "Content",
    Size = UDim2.new(1, -20, 1, -92),
    Position = UDim2.new(0, 10, 0, 86),
    BackgroundTransparency = 1,
}, Main)

local Pages = {}
local function addTab(name)
    local btn = inst("TextButton", {
        Name = name .. "Tab",
        Size = UDim2.new(0, 100, 1, 0),
        BackgroundColor3 = C.btn,
        Text = name,
        TextColor3 = C.textDim,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
    }, TabsBar)
    inst("UICorner", {CornerRadius = UDim.new(0, 8)}, btn)
    local page = inst("ScrollingFrame", {
        Name = name .. "Page",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = C.accent,
        Visible = false,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, Content)
    inst("UIListLayout", {
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, page)
    inst("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6)}, page)
    Pages[name] = {btn = btn, page = page}
    btn.MouseButton1Click:Connect(function()
        S.tab = name
        for n, p in pairs(Pages) do
            p.page.Visible = n == name
            p.btn.BackgroundColor3 = (n == name) and C.accentD or C.btn
            p.btn.TextColor3 = (n == name) and C.text or C.textDim
        end
    end)
    return page
end

local PPlayer = addTab("Jogador")
local PMove   = addTab("Movimento")
local PVis    = addTab("Visuais")
local PMisc   = addTab("Diversos")

Pages.Jogador.btn.BackgroundColor3 = C.accentD
Pages.Jogador.btn.TextColor3 = C.text
Pages.Jogador.page.Visible = true

-- Widgets
local function button(parent, text, callback, color)
    local b = inst("TextButton", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = color or C.btn,
        Text = text,
        TextColor3 = C.text,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        LayoutOrder = #parent:GetChildren(),
    }, parent)
    inst("UICorner", {CornerRadius = UDim.new(0, 8)}, b)
    b.MouseButton1Click:Connect(callback)
    b.MouseEnter:Connect(function() tween(b, {BackgroundColor3 = color and C.accentD or C.btnHover}, 0.15) end)
    b.MouseLeave:Connect(function() tween(b, {BackgroundColor3 = color or C.btn}, 0.15) end)
    return b
end

local function toggle(parent, text, cb)
    local f = inst("Frame", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundTransparency = 1,
        LayoutOrder = #parent:GetChildren(),
    }, parent)
    local lbl = inst("TextLabel", {
        Size = UDim2.new(1, -46, 1, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = C.text,
        Font = Enum.Font.Gotham,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, f)
    local sw = inst("TextButton", {
        Size = UDim2.new(0, 44, 0, 22),
        Position = UDim2.new(1, -44, 0.5, -11),
        BackgroundColor3 = C.off,
        Text = "",
    }, f)
    inst("UICorner", {CornerRadius = UDim.new(1, 0)}, sw)
    local knob = inst("Frame", {
        Size = UDim2.new(0, 18, 0, 18),
        Position = UDim2.new(0, 2, 0.5, -9),
        BackgroundColor3 = C.text,
    }, sw)
    inst("UICorner", {CornerRadius = UDim.new(1, 0)}, knob)
    local on = false
    local function set(o)
        on = o
        tween(sw, {BackgroundColor3 = on and C.on or C.off}, 0.15)
        tween(knob, {Position = on and UDim2.new(0, 24, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)}, 0.15)
        if cb then cb(on) end
    end
    sw.MouseButton1Click:Connect(function() set(not on) end)
    return set
end

local function slider(parent, text, min, max, default, cb)
    local f = inst("Frame", {
        Size = UDim2.new(1, 0, 0, 52),
        BackgroundTransparency = 1,
        LayoutOrder = #parent:GetChildren(),
    }, parent)
    local lbl = inst("TextLabel", {
        Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1,
        Text = text .. " - " .. default,
        TextColor3 = C.text,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, f)
    local bar = inst("Frame", {
        Size = UDim2.new(1, 0, 0, 6),
        Position = UDim2.new(0, 0, 0, 30),
        BackgroundColor3 = C.btn,
    }, f)
    inst("UICorner", {CornerRadius = UDim.new(1, 0)}, bar)
    local fill = inst("Frame", {
        Size = UDim2.new((default - min) / (max - min), 0, 1, 0),
        BackgroundColor3 = C.accent,
    }, bar)
    inst("UICorner", {CornerRadius = UDim.new(1, 0)}, fill)
    local dragging = false
    local function set(v)
        v = math.clamp(math.floor(v), min, max)
        lbl.Text = text .. " - " .. v
        fill.Size = UDim2.new((v - min) / (max - min), 0, 1, 0)
        if cb then cb(v) end
    end
    bar.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
        end
    end)
    UserInputService.InputChanged:Connect(function(i)
        if not dragging then return end
        if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
            local rel = i.Position.X - bar.AbsolutePosition.X
            local pct = math.clamp(rel / math.max(bar.AbsoluteSize.X, 1), 0, 1)
            set(min + (max - min) * pct)
        end
    end)
    UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    set(default)
    return set
end

-- Helpers de personagem
local function getChar() return LocalPlayer.Character end
local function getHum()
    local c = getChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end

-- ====================== ABA: JOGADOR ======================
button(PPlayer, "Copiar Personagem do Jogador", function()
    local target = nil
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then target = p break end
    end
    if not target then return end
    local th = target.Character:FindFirstChildOfClass("Humanoid")
    local lh = getHum()
    local td = th and th:FindFirstChildOfClass("HumanoidDescription")
    if td and lh then
        lh:ApplyDescription(td:Clone())
    end
    local tc = target.Character:FindFirstChild("Body Colors")
    local lc = getChar() and getChar():FindFirstChild("Body Colors")
    if tc and lc then
        for _, prop in ipairs({"HeadColor3", "LeftArmColor3", "LeftLegColor3", "RightArmColor3", "RightLegColor3", "TorsoColor3"}) do
            local ok, val = pcall(function() return tc[prop] end)
            if ok then lc[prop] = val end
        end
    end
end)

button(PPlayer, "Copiar Roupas (Camisa/Calça)", function()
    local target = nil
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then target = p break end
    end
    if not target then return end
    local c = getChar()
    if not c then return end
    local function copyItem(className)
        local src = target.Character:FindFirstChildOfClass(className)
        local old = c:FindFirstChildOfClass(className)
        if old then old:Destroy() end
        if src then src:Clone().Parent = c end
    end
    copyItem("Shirt")
    copyItem("Pants")
    copyItem("ShirtGraphic")
end)

slider(PPlayer, "Velocidade de Caminhada", 16, 160, 16, function(v) S.walkspeed = v end)
toggle(PPlayer, "Ativar Velocidade", function(on) S.speed = on end)

slider(PPlayer, "Pulo (JumpPower)", 50, 250, 50, function(v) S.jumpowv = v end)
toggle(PPlayer, "Ativar Pulo", function(on) S.jumppow = on end)

button(PPlayer, "Resetar Personagem", function() LocalPlayer:LoadCharacter() end)

-- ====================== ABA: MOVIMENTO ======================
toggle(PMove, "Fly", function(on)
    S.fly = on
    if on then
        local c = getChar()
        local hrp = c and c:FindFirstChild("HumanoidRootPart")
        if hrp then
            local bv = inst("BodyVelocity", {Velocity = Vector3.new(0, 0, 0), MaxForce = Vector3.new(1e5, 1e5, 1e5), Parent = hrp})
            local bg = inst("BodyGyro", {CFrame = hrp.CFrame, MaxTorque = Vector3.new(1e5, 1e5, 1e5), P = 3000, Parent = hrp})
            S.bodyVel, S.bodyGyro = bv, bg
            S.flying = true
        end
    else
        S.flying = false
        if S.bodyVel then S.bodyVel:Destroy() end
        if S.bodyGyro then S.bodyGyro:Destroy() end
        S.bodyVel, S.bodyGyro = nil, nil
    end
end)
slider(PMove, "Velocidade do Fly", 20, 240, 40, function(v) S.flyspeed = v end)

toggle(PMove, "Noclip", function(on) S.noclip = on end)
toggle(PMove, "Infinite Jump", function(on) S.infjump = on end)

-- ====================== ABA: VISUAIS ======================
toggle(PVis, "ESP (Highlight)", function(on) S.esp = on end)

-- ====================== ABA: DIVERSOS ======================
button(PMisc, "Reentrar no Servidor", function() LocalPlayer:Rejoin() end)
button(PMisc, "Recarregar Caráter", function() LocalPlayer:LoadCharacter() end)
button(PMisc, "Fechar Menu", function()
    for _, c in ipairs(Conns) do c:Disconnect() end
    ScreenGui:Destroy()
end)

-- ====================== LOOPS ======================
table.insert(Conns, RunService.Stepped:Connect(function()
    if S.noclip then
        local c = getChar()
        if c then
            for _, p in ipairs(c:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end
    end
    if S.flying and S.bodyVel and S.bodyGyro then
        local c = getChar()
        local hrp = c and c:FindFirstChild("HumanoidRootPart")
        local hum = getHum()
        local cam = workspace.CurrentCamera
        if hrp and hum and cam then
            local dir = Vector3.new(0, 0, 0)
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.new(0, 1, 0) end
            if dir.Magnitude > 0 then dir = dir.Unit end
            S.bodyVel.Velocity = dir * S.flyspeed
            S.bodyGyro.CFrame = cam.CFrame
            hum.PlatformStand = true
        end
    end
end))

table.insert(Conns, RunService.Heartbeat:Connect(function()
    local hum = getHum()
    if hum then
        if S.speed then hum.WalkSpeed = S.walkspeed end
        if S.jumppow then hum.JumpPower = S.jumpowv end
    end
end))

table.insert(Conns, UserInputService.JumpRequest:Connect(function()
    if S.infjump then
        local hum = getHum()
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end))

table.insert(Conns, RunService.RenderStepped:Connect(function()
    if S.esp then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                local hrp = p.Character.HumanoidRootPart
                if not hrp:FindFirstChild("BH_ESP") then
                    inst("Highlight", {
                        Name = "BH_ESP",
                        FillColor = C.accent,
                        OutlineColor = C.text,
                        DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
                        Parent = hrp,
                    })
                end
            end
        end
    else
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                local h = p.Character.HumanoidRootPart:FindFirstChild("BH_ESP")
                if h then h:Destroy() end
            end
        end
    end
end))

-- ====================== ARRASTAR / MINIMIZAR ======================
local dragging = false
local dragStart, startPos

local function onDragBegan(input)
    dragging = true
    dragStart = input.Position
    startPos = Main.Position
end
local function onDragEnded() dragging = false end

Title.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        onDragBegan(i)
        local con; con = i.Changed:Connect(function()
            if i.UserInputState == Enum.UserInputState.End then
                con:Disconnect()
                onDragEnded()
            end
        end)
    end
end)
UserInputService.InputChanged:Connect(function(i)
    if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
        local delta = i.Position - dragStart
        Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

local function setMinimized(m)
    S.mini = m
    if m then
        Main.Size = UDim2.new(0, 64, 0, 64)
        Content.Visible = false
        TabsBar.Visible = false
        Title.Visible = false
        CloseBtn.Visible = false
        MiniBtn.Text = "+"
        MiniBtn.Position = UDim2.new(1, -34, 0.5, -15)
    else
        Main.Size = UDim2.new(0, 560, 0, 400)
        Content.Visible = true
        TabsBar.Visible = true
        Title.Visible = true
        CloseBtn.Visible = true
        MiniBtn.Text = "–"
        MiniBtn.Position = UDim2.new(1, -74, 0, 8)
    end
end
MiniBtn.MouseButton1Click:Connect(function() setMinimized(not S.mini) end)

print("[Brookhaven Menu] Carregado.")
