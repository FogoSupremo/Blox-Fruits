--[[
  attack on titan revolution — voo, kill aura, ESP de titans e utilitários
  Runtime: Roblox (Luau), executado via executor de scripts (Synapse X, Script Ware, Hydrogen etc.)
  Preencha os marcados "-- FILL:" antes de usar; as receitas estão nos próprios comentários.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ============================ CONFIGURAÇÃO ============================
local cfg = {
  fly = false,
  fly_speed = 80,
  noclip = false,
  esp = true,
  esp_range = 2500,
  kill_aura = false,
  aura_range = 80,
  nape_aim = false,
  walk_speed = false,
  jump_power = false,
  menu_key = Enum.KeyCode.RightShift,
}

local default_walk_speed = 16
local default_jump_power = 50

-- ===================== FILL: VALORES ESPECÍFICOS DO JOGO =====================
-- Trecho do nome do modelo de titan no Workspace. Ache com um explorer do jogo.
-- Deixe "" para aceitar qualquer modelo que tenha Humanoid.
local TITAN_NAME_FILTER = "" -- FILL: ex. "Titan" | receita: abra o jogo com um explorer e leia o nome do model do titan

-- Remote de ataque/dano do jogo. Ache buscando "Damage", "Hit" ou "Titan" nos scripts locais.
local DAMAGE_REMOTE = nil -- FILL: ex. ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DamageTitan")

-- Nome da parte da nuca (weak point) do titan.
local NAPE_NAME = "" -- FILL: ex. "Nape" | receita: inspecione o modelo de titan com um explorer

-- ===================== ESTADO =====================
local keys = {}
local drawings = {}
local gui = nil
local gui_built = false
local last_strike = 0

-- ===================== HELPERS =====================
local function get_char()
  return LocalPlayer and LocalPlayer.Character
end

local function get_root()
  local c = get_char()
  return c and c:FindFirstChild("HumanoidRootPart")
end

local function get_hum()
  local c = get_char()
  return c and c:FindFirstChildOfClass("Humanoid")
end

local function is_titan(model)
  if not model:IsA("Model") then return false end
  if not model:FindFirstChildOfClass("Humanoid") then return false end
  local name = model.Name:lower()
  if TITAN_NAME_FILTER == "" then return true end
  return name:find(TITAN_NAME_FILTER:lower()) ~= nil
end

local function titan_list()
  local out = {}
  for _, obj in ipairs(Workspace:GetDescendants()) do
    if is_titan(obj) then table.insert(out, obj) end
  end
  return out
end

-- ===================== DESENHO (ESP) =====================
local drawing_available, Drawing = pcall(function()
  return Drawing
end)
if not drawing_available then Drawing = nil end

local function new_draw(kind)
  if not Drawing then return nil end
  local ok, obj = pcall(Drawing.new, kind)
  if not ok then return nil end
  return obj
end

local function hide_draw(d)
  if not d then return end
  for _, obj in pairs(d) do
    if obj and obj.Remove then obj:Remove() end
  end
end

local function esp_draw_for(model)
  local d = {}
  d.lines = {}
  for _ = 1, 4 do
    local line = new_draw("Line")
    if line then
      line.Thickness = 2
      line.Color = Color3.new(1, 0, 0)
      line.Transparency = 1
      line.Visible = false
      table.insert(d.lines, line)
    end
  end
  d.label = new_draw("Text")
  if d.label then
    d.label.Size = 16
    d.label.Center = true
    d.label.Outline = true
    d.label.Color = Color3.new(1, 1, 1)
    d.label.Visible = false
  end
  return d
end

local function update_esp()
  if not cfg.esp then
    for _, d in pairs(drawings) do hide_draw(d) end
    return
  end

  local root = get_root()
  if not root then
    for _, d in pairs(drawings) do hide_draw(d) end
    return
  end

  local list = titan_list()
  local seen = {}

  for _, model in ipairs(list) do
    seen[model] = true
    local d = drawings[model]
    if not d then
      d = esp_draw_for(model)
      drawings[model] = d
    end

    local part = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not part or not hum then
      hide_draw(d)
      continue
    end

    local dist = (part.Position - root.Position).Magnitude
    if dist > cfg.esp_range or hum.Health <= 0 then
      hide_draw(d)
      continue
    end

    local cf, size = model:GetBoundingBox()
    local corners = {
      cf * CFrame.new(-size.X / 2, -size.Y / 2, -size.Z / 2),
      cf * CFrame.new(size.X / 2, -size.Y / 2, -size.Z / 2),
      cf * CFrame.new(size.X / 2, -size.Y / 2, size.Z / 2),
      cf * CFrame.new(-size.X / 2, -size.Y / 2, size.Z / 2),
      cf * CFrame.new(-size.X / 2, size.Y / 2, -size.Z / 2),
      cf * CFrame.new(size.X / 2, size.Y / 2, -size.Z / 2),
      cf * CFrame.new(size.X / 2, size.Y / 2, size.Z / 2),
      cf * CFrame.new(-size.X / 2, size.Y / 2, size.Z / 2),
    }

    local screen = {}
    local on_screen = false
    for _, c in ipairs(corners) do
      local vp, visible = Camera:WorldToViewportPoint(c.Position)
      table.insert(screen, Vector2.new(vp.X, vp.Y))
      if visible then on_screen = true end
    end
    if not on_screen then
      hide_draw(d)
      continue
    end

    local min_x, min_y = math.huge, math.huge
    local max_x, max_y = -math.huge, -math.huge
    for _, p2 in ipairs(screen) do
      min_x = math.min(min_x, p2.X)
      min_y = math.min(min_y, p2.Y)
      max_x = math.max(max_x, p2.X)
      max_y = math.max(max_y, p2.Y)
    end

    local rect = {
      { min_x, min_y, max_x, min_y },
      { max_x, min_y, max_x, max_y },
      { max_x, max_y, min_x, max_y },
      { min_x, max_y, min_x, min_y },
    }
    for i, line in ipairs(d.lines) do
      line.From = Vector2.new(rect[i][1], rect[i][2])
      line.To = Vector2.new(rect[i][3], rect[i][4])
      line.Visible = true
    end

    if d.label then
      d.label.Text = string.format("%s  [%dm]", model.Name, math.floor(dist))
      d.label.Position = Vector2.new((min_x + max_x) / 2, min_y - 18)
      d.label.Visible = true
    end
  end

  for model, d in pairs(drawings) do
    if not seen[model] then hide_draw(d) end
  end
end

-- ===================== KILL AURA =====================
local function nearest_titan(range)
  local root = get_root()
  if not root then return nil end
  local best, best_d = nil, range
  for _, obj in ipairs(titan_list()) do
    local part = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart")
    local hum = obj:FindFirstChildOfClass("Humanoid")
    if part and hum and hum.Health > 0 then
      local d = (part.Position - root.Position).Magnitude
      if d < best_d then
        best, best_d = obj, d
      end
    end
  end
  return best
end

local function strike_titan(target)
  -- Hitbox expander: partes grandes, sem colisão e visíveis para garantir o golpe.
  for _, p in ipairs(target:GetDescendants()) do
    if p:IsA("BasePart") then
      p.Size = Vector3.new(30, 30, 30)
      p.CanCollide = false
      p.Transparency = 0.5
    end
  end

  -- FILL: disparar o remoto de dano do jogo. A assinatura depende de cada build.
  if DAMAGE_REMOTE then
    pcall(function()
      DAMAGE_REMOTE:FireServer(target)
    end)
  end
end

-- ===================== VOO / NOCLIP / STATUS =====================
RunService.Heartbeat:Connect(function()
  local ok, err = pcall(function()
    local root, hum = get_root(), get_hum()

    if cfg.fly and root and hum then
      hum.PlatformStand = true
      local cf = Camera.CFrame
      local move = Vector3.zero
      if keys[Enum.KeyCode.W] then move = move + cf.LookVector end
      if keys[Enum.KeyCode.S] then move = move - cf.LookVector end
      if keys[Enum.KeyCode.A] then move = move - cf.RightVector end
      if keys[Enum.KeyCode.D] then move = move + cf.RightVector end
      if keys[Enum.KeyCode.Space] then move = move + Vector3.new(0, 1, 0) end
      if keys[Enum.KeyCode.LeftShift] then move = move - Vector3.new(0, 1, 0) end
      if move.Magnitude > 0 then move = move.Unit end
      root.AssemblyLinearVelocity = move * cfg.fly_speed
    end

    if cfg.noclip then
      local c = get_char()
      if c then
        for _, p in ipairs(c:GetDescendants()) do
          if p:IsA("BasePart") then p.CanCollide = false end
        end
      end
    end

    if cfg.walk_speed and hum then hum.WalkSpeed = 60 end
    if cfg.jump_power and hum then hum.JumpPower = 120 end
  end)
  if not ok then warn("[AOTR]", tostring(err)) end
end)

-- Kill aura automática (golpe por tick enquanto um titan estiver no alcance).
RunService.Heartbeat:Connect(function()
  if not cfg.kill_aura then return end
  local now = tick()
  if now - last_strike < 0.3 then return end
  local t = nearest_titan(cfg.aura_range)
  if t then
    last_strike = now
    strike_titan(t)
  end
end)

-- Mira na nuca do titan mais próximo (segure botão direito do mouse).
RunService.RenderStepped:Connect(function()
  if not cfg.nape_aim then return end
  if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return end
  local t = nearest_titan(cfg.aura_range)
  if not t then return end
  if NAPE_NAME == "" then return end
  local nape = t:FindFirstChild(NAPE_NAME) or t:FindFirstChild("HumanoidRootPart") or t:FindFirstChildWhichIsA("BasePart")
  local root = get_root()
  if not nape or not root then return end
  Camera.CFrame = CFrame.lookAt(root.Position, nape.Position)
end)

-- ESP.
RunService.RenderStepped:Connect(function()
  local ok, err = pcall(update_esp)
  if not ok then warn("[AOTR] esp:", tostring(err)) end
end)

-- ===================== MENU (GUI) =====================
local function build_gui()
  if gui_built then return end
  gui_built = true

  local sg = Instance.new("ScreenGui")
  sg.Name = "AOTR_Menu"
  sg.ResetOnSpawn = false
  local ok = pcall(function()
    sg.Parent = LocalPlayer:WaitForChild("PlayerGui")
  end)
  if not ok then return end
  gui = sg

  local frame = Instance.new("Frame")
  frame.Size = UDim2.new(0, 220, 0, 330)
  frame.Position = UDim2.new(0, 20, 0, 120)
  frame.BackgroundColor3 = Color3.new(0.08, 0.08, 0.1)
  frame.BorderSizePixel = 0
  frame.Parent = sg
  pcall(function() Instance.new("UICorner", frame) end)

  local title = Instance.new("TextLabel")
  title.Size = UDim2.new(1, 0, 0, 24)
  title.BackgroundTransparency = 1
  title.Text = "AOT Revolution"
  title.TextColor3 = Color3.new(1, 1, 1)
  title.Font = Enum.Font.GothamBold
  title.TextSize = 16
  title.Parent = frame

  local y = 34

  local function toggle_btn(label, key)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -20, 0, 28)
    btn.Position = UDim2.new(0, 10, 0, y)
    y = y + 34
    btn.BackgroundColor3 = Color3.new(0.16, 0.16, 0.2)
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.Gotham
    btn.TextSize = 14
    btn.BorderSizePixel = 0
    btn.Parent = frame
    pcall(function() Instance.new("UICorner", btn) end)

    local function refresh()
      btn.Text = label .. " [" .. (cfg[key] and "ON" or "OFF") .. "]"
      btn.BackgroundColor3 = cfg[key] and Color3.new(0.2, 0.7, 0.3) or Color3.new(0.16, 0.16, 0.2)
    end
    btn.MouseButton1Click:Connect(function()
      cfg[key] = not cfg[key]
      refresh()
    end)
    refresh()
    return btn
  end

  toggle_btn("Fly", "fly")
  toggle_btn("Noclip", "noclip")
  toggle_btn("ESP de titans", "esp")
  toggle_btn("Kill aura (automático)", "kill_aura")
  toggle_btn("Mira na nuca (clique dir)", "nape_aim")
  toggle_btn("WalkSpeed 60", "walk_speed")
  toggle_btn("JumpPower 120", "jump_power")

  local unload = Instance.new("TextButton")
  unload.Size = UDim2.new(1, -20, 0, 28)
  unload.Position = UDim2.new(0, 10, 0, y)
  unload.BackgroundColor3 = Color3.new(0.7, 0.2, 0.2)
  unload.TextColor3 = Color3.new(1, 1, 1)
  unload.Font = Enum.Font.Gotham
  unload.TextSize = 14
  unload.BorderSizePixel = 0
  unload.Text = "Unload"
  unload.Parent = frame
  pcall(function() Instance.new("UICorner", unload) end)
  unload.MouseButton1Click:Connect(function()
    cfg.fly, cfg.noclip, cfg.esp, cfg.kill_aura, cfg.nape_aim = false, false, false, false, false
    for _, d in pairs(drawings) do hide_draw(d) end
    drawings = {}
    if gui then gui:Destroy() end
    gui = nil
    gui_built = false
  end)
end

local function toggle_menu()
  build_gui()
  if gui then gui.Enabled = not gui.Enabled end
end

UserInputService.InputBegan:Connect(function(input, processed)
  if processed then return end
  if input.KeyCode == cfg.menu_key then toggle_menu() end
  keys[input.KeyCode] = true
end)
UserInputService.InputEnded:Connect(function(input)
  keys[input.KeyCode] = nil
end)

-- Inicializa menu fechado; pressione RightShift para abrir.
build_gui()
if gui then gui.Enabled = false end

print("[AOTR] attack on titan revolution carregado. RightShift abre o menu.")
print("[AOTR] Preencha os marcados -- FILL: no topo do script antes de usar kill aura / mira na nuca.")
