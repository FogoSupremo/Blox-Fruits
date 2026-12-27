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
  walk_speed_value = 60,
  jump_power = false,
  jump_power_value = 120,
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
local active_slider = nil
local minimized = false

-- ===================== HELPERS =====================
local function clamp(v, lo, hi)
  return math.min(hi, math.max(lo, v))
end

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

    if cfg.walk_speed and hum then hum.WalkSpeed = cfg.walk_speed_value end
    if cfg.jump_power and hum then hum.JumpPower = cfg.jump_power_value end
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

-- ===================== MENU (GUI INTERATIVO) =====================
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

  local frame_w = 250
  local frame = Instance.new("Frame")
  frame.Name = "AOTR_Frame"
  frame.Size = UDim2.new(0, frame_w, 0, 30)
  frame.Position = UDim2.new(0, 20, 0, 120)
  frame.BackgroundColor3 = Color3.new(0.07, 0.07, 0.09)
  frame.BorderSizePixel = 0
  frame.Parent = sg
  pcall(function()
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = frame
  end)

  -- Barra de título (arrastável) com minimizar e fechar.
  local titlebar = Instance.new("Frame")
  titlebar.Size = UDim2.new(1, 0, 0, 30)
  titlebar.BackgroundTransparency = 1
  titlebar.BorderSizePixel = 0
  titlebar.Parent = frame

  local title = Instance.new("TextLabel")
  title.Size = UDim2.new(1, -60, 1, 0)
  title.Position = UDim2.new(0, 10, 0, 0)
  title.BackgroundTransparency = 1
  title.Text = "AOT Revolution"
  title.TextColor3 = Color3.new(1, 1, 1)
  title.Font = Enum.Font.GothamBold
  title.TextSize = 16
  title.TextXAlignment = Enum.TextXAlignment.Left
  title.Parent = titlebar

  local min_btn = Instance.new("TextButton")
  min_btn.Size = UDim2.new(0, 24, 0, 24)
  min_btn.Position = UDim2.new(1, -54, 0, 3)
  min_btn.BackgroundColor3 = Color3.new(0.16, 0.16, 0.2)
  min_btn.TextColor3 = Color3.new(1, 1, 1)
  min_btn.Text = "—"
  min_btn.Font = Enum.Font.GothamBold
  min_btn.TextSize = 16
  min_btn.BorderSizePixel = 0
  min_btn.Parent = titlebar
  pcall(function()
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = min_btn
  end)

  local close_btn = Instance.new("TextButton")
  close_btn.Size = UDim2.new(0, 24, 0, 24)
  close_btn.Position = UDim2.new(1, -26, 0, 3)
  close_btn.BackgroundColor3 = Color3.new(0.7, 0.2, 0.2)
  close_btn.TextColor3 = Color3.new(1, 1, 1)
  close_btn.Text = "×"
  close_btn.Font = Enum.Font.GothamBold
  close_btn.TextSize = 16
  close_btn.BorderSizePixel = 0
  close_btn.Parent = titlebar
  pcall(function()
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = close_btn
  end)

  local content = Instance.new("Frame")
  content.Name = "Content"
  content.Size = UDim2.new(1, -20, 1, -34)
  content.Position = UDim2.new(0, 10, 0, 34)
  content.BackgroundTransparency = 1
  content.BorderSizePixel = 0
  content.Parent = frame
  pcall(function()
    local c = Instance.new("UIListLayout")
    c.Padding = UDim.new(0, 6)
    c.SortOrder = Enum.SortOrder.LayoutOrder
    c.Parent = content
  end)

  local y_acc = 0
  local content_w = frame_w - 20

  local function section(text)
    y_acc = y_acc + 6
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 16)
    lbl.Position = UDim2.new(0, 0, 0, y_acc)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Color3.new(0.6, 0.6, 0.7)
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.LayoutOrder = y_acc
    lbl.Parent = content
    y_acc = y_acc + 18
    return y_acc
  end

  local function toggle_btn(label, key)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 26)
    btn.Position = UDim2.new(0, 0, 0, y_acc)
    btn.BackgroundColor3 = Color3.new(0.16, 0.16, 0.2)
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.Gotham
    btn.TextSize = 13
    btn.BorderSizePixel = 0
    btn.LayoutOrder = y_acc
    btn.Parent = content
    pcall(function()
      local c = Instance.new("UICorner")
      c.CornerRadius = UDim.new(0, 6)
      c.Parent = btn
    end)

    local function refresh()
      btn.Text = label .. "  [" .. (cfg[key] and "ON" or "OFF") .. "]"
      btn.BackgroundColor3 = cfg[key] and Color3.new(0.18, 0.75, 0.35) or Color3.new(0.16, 0.16, 0.2)
    end
    btn.MouseButton1Click:Connect(function()
      cfg[key] = not cfg[key]
      refresh()
    end)
    refresh()
    y_acc = y_acc + 32
    return btn
  end

  local function slider(label, key, min_v, max_v, step_v)
    local row_w = content_w

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(0, 110, 0, 18)
    lbl.Position = UDim2.new(0, 0, 0, y_acc)
    lbl.BackgroundTransparency = 1
    lbl.Text = label .. ": " .. tostring(cfg[key])
    lbl.TextColor3 = Color3.new(1, 1, 1)
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.LayoutOrder = y_acc
    lbl.Parent = content

    local track = Instance.new("Frame")
    track.Size = UDim2.new(1, -120, 0, 10)
    track.Position = UDim2.new(0, 120, 0, y_acc + 2)
    track.BackgroundColor3 = Color3.new(0.14, 0.14, 0.18)
    track.BorderSizePixel = 0
    track.LayoutOrder = y_acc
    track.Parent = content
    pcall(function()
      local c = Instance.new("UICorner")
      c.CornerRadius = UDim.new(0, 5)
      c.Parent = track
    end)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = Color3.new(0.2, 0.7, 0.35)
    fill.BorderSizePixel = 0
    fill.Parent = track
    pcall(function()
      local c = Instance.new("UICorner")
      c.CornerRadius = UDim.new(0, 5)
      c.Parent = fill
    end)

    local knob = Instance.new("TextButton")
    knob.Size = UDim2.new(0, 16, 0, 18)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    knob.Text = ""
    knob.Parent = track
    pcall(function()
      local c = Instance.new("UICorner")
      c.CornerRadius = UDim.new(0, 8)
      c.Parent = knob
    end)

    local s = {
      knob = knob,
      fill = fill,
      track = track,
      label = lbl,
      min = min_v,
      max = max_v,
      step = step_v,
      key = key,
      label_text = label .. ": ",
    }

    local function apply(rel)
      rel = clamp(rel, 0, 1)
      local value = min_v + (max_v - min_v) * rel
      if step_v then value = math.floor(value / step_v + 0.5) * step_v end
      value = clamp(value, min_v, max_v)
      cfg[key] = value
      local kx = rel * (track.AbsoluteSize.X - knob.AbsoluteSize.X)
      knob.Position = UDim2.new(0, kx, 0, 0)
      fill.Size = UDim2.new(rel, 0, 1, 0)
      lbl.Text = label .. ": " .. tostring(value)
    end

    -- Inicializa posição do knob conforme valor atual (aguarda render para AbsoluteSize).
    local init_done = false
    local function init_pos()
      if init_done then return end
      init_done = true
      local rel = (cfg[key] - min_v) / (max_v - min_v)
      apply(rel)
    end
    track:GetPropertyChangedSignal("AbsoluteSize"):Connect(init_pos)
    knob:GetPropertyChangedSignal("AbsoluteSize"):Connect(init_pos)
    task.defer(init_pos)

    knob.InputBegan:Connect(function(input)
      if input.UserInputType == Enum.UserInputType.MouseButton1 then
        active_slider = s
        local m = UserInputService:GetMouseLocation()
        local rel = (m.X - track.AbsolutePosition.X) / track.AbsoluteSize.X
        apply(rel)
      end
    end)

    y_acc = y_acc + 42
    return s
  end

  -- Conteúdo -----------------------------------------------------------
  section("MOVIMENTO")
  toggle_btn("Fly", "fly")
  toggle_btn("Noclip", "noclip")
  toggle_btn("WalkSpeed", "walk_speed")
  slider("WalkSpeed", "walk_speed_value", 30, 160, 10)
  toggle_btn("JumpPower", "jump_power")
  slider("JumpPower", "jump_power_value", 50, 300, 10)

  section("COMBATE")
  toggle_btn("Kill aura", "kill_aura")
  slider("Aura range", "aura_range", 20, 300, 10)
  toggle_btn("Mira na nuca", "nape_aim")

  section("VISUAL")
  toggle_btn("ESP de titans", "esp")
  slider("ESP range", "esp_range", 500, 6000, 100)
  slider("Fly speed", "fly_speed", 40, 300, 10)

  local unload = Instance.new("TextButton")
  unload.Size = UDim2.new(1, 0, 0, 28)
  unload.Position = UDim2.new(0, 0, 0, y_acc)
  unload.BackgroundColor3 = Color3.new(0.7, 0.2, 0.2)
  unload.TextColor3 = Color3.new(1, 1, 1)
  unload.Font = Enum.Font.Gotham
  unload.TextSize = 13
  unload.BorderSizePixel = 0
  unload.LayoutOrder = y_acc
  unload.Text = "Unload"
  unload.Parent = content
  pcall(function()
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = unload
  end)
  unload.MouseButton1Click:Connect(function()
    cfg.fly, cfg.noclip, cfg.esp, cfg.kill_aura, cfg.nape_aim = false, false, false, false, false
    cfg.walk_speed, cfg.jump_power = false, false
    for _, d in pairs(drawings) do hide_draw(d) end
    drawings = {}
    if gui then gui:Destroy() end
    gui = nil
    gui_built = false
    minimized = false
  end)

  y_acc = y_acc + 36
  frame.Size = UDim2.new(0, frame_w, 0, 34 + y_acc)

  -- Arrastar pela barra de título.
  local dragging = false
  local drag_start = nil
  local start_pos = nil
  titlebar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
      dragging = true
      drag_start = input.Position
      start_pos = frame.Position
    end
  end)
  titlebar.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
      dragging = false
    end
  end)

  -- Arrastar sliders com o mouse (global) e fechar arrasto ao soltar.
  UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.TouchMovement) then
      local delta = input.Position - drag_start
      frame.Position = UDim2.new(start_pos.X.Scale, start_pos.X.Offset + delta.X, start_pos.Y.Scale, start_pos.Y.Offset + delta.Y)
    end
    if active_slider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.TouchMovement) then
      local m = UserInputService:GetMouseLocation()
      local t = active_slider.track
      local rel = (m.X - t.AbsolutePosition.X) / t.AbsoluteSize.X
      active_slider.apply(rel)
    end
  end)
  UserInputService.InputEnded:Connect(function()
    active_slider = nil
  end)

  -- Minimizar / restaurar.
  local function set_minimized(state)
    minimized = state
    if state then
      content.Visible = false
      frame.Size = UDim2.new(0, frame_w, 0, 30)
      min_btn.Text = "+"
    else
      content.Visible = true
      frame.Size = UDim2.new(0, frame_w, 0, 34 + y_acc)
      min_btn.Text = "—"
    end
  end
  min_btn.MouseButton1Click:Connect(function()
    set_minimized(not minimized)
  end)

  close_btn.MouseButton1Click:Connect(function()
    cfg.fly, cfg.noclip, cfg.esp, cfg.kill_aura, cfg.nape_aim = false, false, false, false, false
    cfg.walk_speed, cfg.jump_power = false, false
    for _, d in pairs(drawings) do hide_draw(d) end
    drawings = {}
    if gui then gui:Destroy() end
    gui = nil
    gui_built = false
    minimized = false
    active_slider = nil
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
