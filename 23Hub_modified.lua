-- MM2 Hub: ESP, Player, Move, Skins, Visual, Binds (все в одном файле).
-- Имена Knife / Gun / GunDrop / Handle взяты из общеизвестного поведения MM2 и на текущей версии не проверены.
-- Числовые значения по умолчанию (скорость, прыжок, полёт) ничем не откалиброваны.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local lp = Players.LocalPlayer

local env = (getgenv and getgenv()) or _G
if env.MM2Hub then pcall(env.MM2Hub.Unload) end
if env.MM2Esp then pcall(env.MM2Esp.Unload) end

local KNIFE, GUN, GUN_DROP = "Knife", "Gun", "GunDrop"
local ROLE_COLORS = {
    murderer = Color3.fromRGB(255, 50, 50),
    sheriff = Color3.fromRGB(50, 120, 255),
    innocent = Color3.fromRGB(60, 220, 100),
}
local WEAPONS = {"Knife", "Gun"}
local WEAPON_LABEL = {Knife = "Нож", Gun = "Пистолет"}

local WHITE = Color3.new(1, 1, 1)
local ACCENT = Color3.fromRGB(160, 95, 240)
local ACCENT_LIGHT = Color3.fromRGB(205, 170, 255)
local PANEL = Color3.fromRGB(44, 32, 80)
local OFFC = Color3.fromRGB(28, 20, 52)

local on = {
    esp = true, murderer = true, sheriff = true, innocent = true, gun = true,
    speed = false, jump = false, infjump = false, noclip = false, fov = false,
    fly = false, bhop = false, stretch = false, clicktp = false, invis = false,
    cursor = false, clouds = false, skins = true, custom = true, quick = false,
    aimbot = false, tracers = false,
}
local val = {
    speed = 50, jump = 80, fov = 90, alpha = 0, noclip = 16,
    fly = 60, hop = 40, stretch = 0.7,
    cursorSize = 12, cover = 0.6, density = 0.7,
    aimFov = 180, aimSmooth = 0.18, tracerLife = 8,
}

local conns, cleanups, listeners, api = {}, {}, {}, {}
local fovStroke
local alive = true

local function bind(signal, fn) table.insert(conns, signal:Connect(fn)) end
local function onUnload(fn) table.insert(cleanups, fn) end

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end

local function corner(o, r) new("UICorner", {CornerRadius = UDim.new(0, r)}, o) end

local function setOn(key, v)
    on[key] = v
    for _, f in ipairs(listeners) do f(key) end
end

local function hum()
    local c = lp.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function hrp()
    local c = lp.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function findTool(name)
    local c, b = lp.Character, lp:FindFirstChildOfClass("Backpack")
    return (c and c:FindFirstChild(name)) or (b and b:FindFirstChild(name))
end

local parentGui
if gethui then local ok, h = pcall(gethui) if ok then parentGui = h end end
parentGui = parentGui or game:GetService("CoreGui")
local gui = new("ScreenGui", {Name = "MM2Hub", ResetOnSpawn = false}, parentGui)
local curGui = new("ScreenGui", {Name = "MM2HubCursor", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1000}, parentGui)

local function Unload()
    if not alive then return end
    alive = false
    for k in pairs(on) do on[k] = false end
    for i = #cleanups, 1, -1 do pcall(cleanups[i]) end
    for _, c in ipairs(conns) do c:Disconnect() end
    gui:Destroy()
    curGui:Destroy()
    env.MM2Hub = nil
end
env.MM2Hub = {Unload = Unload}

-- ===== ESP =====
do
    local hlFolder = new("Folder", {Name = "Highlights"}, gui)
    local marks = {}

    local function mark(key, adornee, color)
        local h = marks[key]
        if not h or not h.Parent then
            h = new("Highlight", {
                FillTransparency = 0.5, OutlineColor = WHITE,
                DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
            }, hlFolder)
            marks[key] = h
        end
        h.Adornee = adornee
        h.FillColor = color
    end

    local function unmark(key)
        if marks[key] then marks[key]:Destroy() marks[key] = nil end
    end

    local function roleOf(plr)
        local c, b = plr.Character, plr:FindFirstChildOfClass("Backpack")
        local function has(n) return (c and c:FindFirstChild(n)) or (b and b:FindFirstChild(n)) end
        if has(KNIFE) then return "murderer" end
        if has(GUN) then return "sheriff" end
        return "innocent"
    end

    local function updateEsp()
        local present = {}
        if on.esp then
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= lp and plr.Character then
                    local role = roleOf(plr)
                    if on[role] then
                        present[plr] = true
                        mark(plr, plr.Character, ROLE_COLORS[role])
                    end
                end
            end
            if on.gun then
                local drop = workspace:FindFirstChild(GUN_DROP, true)
                if drop then present.gun = true mark("gun", drop, Color3.fromRGB(255, 220, 0)) end
            end
        end
        for key in pairs(marks) do
            if not present[key] then unmark(key) end
        end
    end

    task.spawn(function()
        while alive do
            pcall(updateEsp)
            task.wait(0.5)
        end
    end)
end

-- ===== Player: скорость, прыжок, FOV, Infinite Jump, Noclip, невидимость =====
do
    local origSpeed = setmetatable({}, {__mode = "k"})
    local origJump = setmetatable({}, {__mode = "k"})
    local origFov

    local function playerStep()
        local h = hum()
        if h then
            if on.speed then
                if origSpeed[h] == nil then origSpeed[h] = h.WalkSpeed end
                h.WalkSpeed = val.speed
            elseif origSpeed[h] ~= nil then
                h.WalkSpeed = origSpeed[h]
                origSpeed[h] = nil
            end
            if on.jump then
                if origJump[h] == nil then origJump[h] = h.JumpPower end
                h.UseJumpPower = true
                h.JumpPower = val.jump
            elseif origJump[h] ~= nil then
                h.JumpPower = origJump[h]
                origJump[h] = nil
            end
        end
        local cam = workspace.CurrentCamera
        if cam then
            if on.fov then
                if not origFov then origFov = cam.FieldOfView end
                cam.FieldOfView = val.fov
            elseif origFov then
                cam.FieldOfView = origFov
                origFov = nil
            end
        end
    end
    bind(RunService.RenderStepped, playerStep)
    onUnload(function() playerStep() end)

    bind(UIS.JumpRequest, function()
        local h = hum()
        if on.infjump and h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end)

    -- Noclip: отключает столкновения у частей персонажа, при выключении возвращает их
    local noclipParts = setmetatable({}, {__mode = "k"})
    local function noclipRestore()
        for p in pairs(noclipParts) do
            if p.Parent then p.CanCollide = true end
            noclipParts[p] = nil
        end
    end
    bind(RunService.Stepped, function()
        if not on.noclip then
            if next(noclipParts) then noclipRestore() end
            return
        end
        local c = lp.Character
        if not c then return end
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then
                noclipParts[p] = true
                p.CanCollide = false
            end
        end
    end)
    onUnload(noclipRestore)

    -- Скорость в Noclip: добавляет движение сверх WalkSpeed, если ползунок выше текущей скорости
    bind(RunService.Heartbeat, function(dt)
        if not on.noclip or on.fly then return end
        local h, root = hum(), hrp()
        if not h or not root or h.Health <= 0 then return end
        local extra = val.noclip - h.WalkSpeed
        local move = h.MoveDirection
        if extra > 0 and move.Magnitude > 0 then
            root.CFrame = root.CFrame + move * extra * dt
        end
    end)

    -- Невидимость: только на твоём экране (Transparency клиента не реплицируется на сервер)
    local invisOrig = setmetatable({}, {__mode = "k"})
    local function invisRestore()
        for o, tr in pairs(invisOrig) do
            if o.Parent then o.Transparency = tr end
            invisOrig[o] = nil
        end
    end
    bind(RunService.Heartbeat, function()
        if not on.invis then
            if next(invisOrig) then invisRestore() end
            return
        end
        local c = lp.Character
        if not c then return end
        for _, d in ipairs(c:GetDescendants()) do
            if (d:IsA("BasePart") or d:IsA("Decal")) and not d:FindFirstAncestorOfClass("Tool") then
                if invisOrig[d] == nil then invisOrig[d] = d.Transparency end
                d.Transparency = 1
            end
        end
    end)
    onUnload(invisRestore)
end

-- ===== Aim assist + projectile tracers (client-side, heuristic detection) =====
do
    local tracerFolder = new("Folder", {Name = "MM2HubTracers"}, workspace)
    local activeTracers = setmetatable({}, {__mode = "k"})

    local function hasKnife(plr)
        local c, b = plr.Character, plr:FindFirstChildOfClass("Backpack")
        return (c and c:FindFirstChild(KNIFE)) or (b and b:FindFirstChild(KNIFE))
    end

    local function getAimTarget()
        local cam = workspace.CurrentCamera
        if not cam then return nil end
        local mouse = UIS:GetMouseLocation()
        local best, bestDistance = nil, val.aimFov
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= lp and hasKnife(plr) then
                local character = plr.Character
                local h = character and character:FindFirstChildOfClass("Humanoid")
                local part = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
                if h and h.Health > 0 and part and part:IsA("BasePart") then
                    local screen, visible = cam:WorldToViewportPoint(part.Position)
                    if visible and screen.Z > 0 then
                        local distance = (Vector2.new(screen.X, screen.Y) - mouse).Magnitude
                        if distance < bestDistance then
                            local params = RaycastParams.new()
                            params.FilterType = Enum.RaycastFilterType.Exclude
                            params.FilterDescendantsInstances = {lp.Character}
                            local hit = workspace:Raycast(cam.CFrame.Position, part.Position - cam.CFrame.Position, params)
                            if not hit or hit.Instance:IsDescendantOf(character) then
                                best, bestDistance = part, distance
                            end
                        end
                    end
                end
            end
        end
        return best
    end

    local fovCircle = new("Frame", {
        Name = "AimFOV", AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(val.aimFov * 2, val.aimFov * 2),
        BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
    }, curGui)
    corner(fovCircle, 999)
    fovStroke = new("UIStroke", {Color = ACCENT, Thickness = 1.5, Transparency = 0.12}, fovCircle)

    bind(RunService.RenderStepped, function(dt)
        local mouse = UIS:GetMouseLocation()
        fovCircle.Position = UDim2.fromOffset(mouse.X, mouse.Y)
        fovCircle.Size = UDim2.fromOffset(val.aimFov * 2, val.aimFov * 2)
        fovCircle.Visible = on.aimbot
        if not on.aimbot or not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return end
        local cam = workspace.CurrentCamera
        local target = getAimTarget()
        if not cam or not target or not target.Parent then return end
        local desired = CFrame.lookAt(cam.CFrame.Position, target.Position)
        local alpha = math.clamp(val.aimSmooth * math.max(dt, 1 / 240) * 60, 0.01, 1)
        cam.CFrame = cam.CFrame:Lerp(desired, alpha)
    end)

    local function projectileCandidate(part)
        if not part:IsA("BasePart") then return false end
        if lp.Character and part:IsDescendantOf(lp.Character) then return false end
        local names = {part.Name}
        local parent = part.Parent
        for _ = 1, 3 do
            if not parent then break end
            table.insert(names, parent.Name)
            parent = parent.Parent
        end
        local text = table.concat(names, " "):lower()
        return text:find("bullet", 1, true) or text:find("projectile", 1, true)
            or text:find("knife", 1, true) or text:find("throw", 1, true)
            or text:find("kunai", 1, true) or text:find("dart", 1, true)
            or text:find("shuriken", 1, true)
    end

    local function addTracer(part)
        if not on.tracers or activeTracers[part] or not part.Parent then return end
        activeTracers[part] = true
        local anchor = Instance.new("Part")
        anchor.Name = "MM2HubTracerOrigin"
        anchor.Size = Vector3.new(0.05, 0.05, 0.05)
        anchor.CFrame = CFrame.new(part.Position)
        anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = true, false, false, false
        anchor.Transparency = 1
        anchor.Parent = tracerFolder
        local startAttachment = Instance.new("Attachment")
        startAttachment.Parent = anchor
        local endAttachment = Instance.new("Attachment")
        endAttachment.Parent = part
        local beam = Instance.new("Beam")
        beam.Attachment0, beam.Attachment1 = startAttachment, endAttachment
        beam.FaceCamera = true
        beam.Width0, beam.Width1 = 0.12, 0.025
        beam.LightEmission = 1
        beam.Color = ColorSequence.new(Color3.fromRGB(255, 190, 50))
        beam.Parent = anchor
        task.delay(val.tracerLife, function()
            if beam then beam:Destroy() end
            if endAttachment then endAttachment:Destroy() end
            if anchor then anchor:Destroy() end
            activeTracers[part] = nil
        end)
        part.AncestryChanged:Connect(function(_, parent)
            if parent == nil then
                if beam then beam:Destroy() end
                if endAttachment then endAttachment:Destroy() end
                if anchor then anchor:Destroy() end
                activeTracers[part] = nil
            end
        end)
    end

    local function scanProjectiles()
        if not on.tracers then return end
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("BasePart") and projectileCandidate(obj) then addTracer(obj) end
        end
    end
    local addedConn = workspace.DescendantAdded:Connect(function(obj)
        if on.tracers and obj:IsA("BasePart") and projectileCandidate(obj) then addTracer(obj) end
    end)
    table.insert(conns, addedConn)
    task.spawn(function()
        while alive do
            pcall(scanProjectiles)
            task.wait(1)
        end
    end)
    onUnload(function()
        tracerFolder:Destroy()
        table.clear(activeTracers)
    end)

end

-- ===== Окно =====
local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(800, 600)
local main = new("Frame", {
    Size = UDim2.fromOffset(math.max(320, math.min(520, vp.X - 24)), math.max(300, math.min(430, vp.Y - 24))),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    BackgroundColor3 = WHITE,
    BorderSizePixel = 0,
}, gui)
corner(main, 14)
new("UIStroke", {Color = ACCENT, Thickness = 1.6, Transparency = 0.12}, main)
new("ImageLabel", {Name = "Shadow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 24, 1, 24), BackgroundTransparency = 1, Image = "rbxassetid://6014261993", ImageColor3 = Color3.new(0,0,0), ImageTransparency = 0.45, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(49,49,450,450), ZIndex = 0}, main)
new("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(46, 30, 92), Color3.fromRGB(20, 14, 40)),
    Rotation = 90,
}, main)

local title = new("TextLabel", {
    Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 0),
    BackgroundTransparency = 1, Text = "23 HUB  /  MM2",
    TextColor3 = WHITE, TextSize = 16, Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Center,
}, main)

do -- перетаскивание за заголовок
    local dragging, startPos, startInput
    bind(title.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, startPos, startInput = true, main.Position, i.Position
        end
    end)
    bind(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - startInput
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    bind(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

local tabBar = new("ScrollingFrame", {
    Size = UDim2.new(1, -28, 0, 32), Position = UDim2.fromOffset(14, 38),
    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0,
    ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.X,
}, main)
new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10)}, tabBar)

local pagesHolder = new("Frame", {
    Size = UDim2.new(1, -20, 1, -82), Position = UDim2.fromOffset(10, 76), BackgroundTransparency = 1,
}, main)

local pages, tabButtons, setters = {}, {}, {}

local function nextOrder(o)
    local n = (o:GetAttribute("n") or 0) + 1
    o:SetAttribute("n", n)
    return n
end

local function switchTab(name)
    for n, page in pairs(pages) do page.Visible = (n == name) end
    for n, b in pairs(tabButtons) do
        b.TextColor3 = (n == name) and WHITE or ACCENT_LIGHT
        b.BackgroundTransparency = (n == name) and 0.08 or 0.45
        b.BackgroundColor3 = (n == name) and PANEL or OFFC
        b.Underline.Visible = (n == name)
    end
end

local function addTab(name)
    local b = new("TextButton", {
        Size = UDim2.new(0, 92, 1, 0), BackgroundColor3 = PANEL, BackgroundTransparency = 0.35, Text = name,
        TextSize = 13, Font = Enum.Font.GothamBold, TextColor3 = ACCENT_LIGHT, AutoButtonColor = false,
    }, tabBar)
    new("Frame", {
        Name = "Underline", Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -3),
        BackgroundColor3 = ACCENT, BorderSizePixel = 0, Visible = false,
    }, b)
    corner(b, 7)
    local page = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false}, pagesHolder)
    pages[name], tabButtons[name] = page, b
    bind(b.MouseButton1Click, function() switchTab(name) end)
    return page
end

local function addColumn(page, xScale, xOffset, wScale, wOffset)
    local col = new("ScrollingFrame", {
        Size = UDim2.new(wScale, wOffset, 1, 0), Position = UDim2.new(xScale, xOffset, 0, 0),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
        ScrollBarImageColor3 = ACCENT, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, page)
    new("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, col)
    return col
end

local function addSection(col, name)
    local sec = new("Frame", {
        Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = PANEL, BackgroundTransparency = 0.25, BorderSizePixel = 0,
        LayoutOrder = nextOrder(col),
    }, col)
    corner(sec, 8)
    new("UIStroke", {Color = ACCENT, Thickness = 1, Transparency = 0.5}, sec)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
    }, sec)
    new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, sec)
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = name,
        TextColor3 = ACCENT_LIGHT, TextSize = 13, Font = Enum.Font.GothamBold, LayoutOrder = 0,
    }, sec)
    return sec
end

local function addToggle(sec, label, key)
    local row = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Text = "",
        AutoButtonColor = false, LayoutOrder = nextOrder(sec),
    }, sec)
    local box = new("Frame", {
        Size = UDim2.fromOffset(16, 16), Position = UDim2.new(0, 0, 0.5, -8),
        BackgroundColor3 = OFFC, BorderSizePixel = 0,
    }, row)
    corner(box, 4)
    new("UIStroke", {Color = ACCENT, Thickness = 1}, box)
    new("TextLabel", {
        Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(24, 0), BackgroundTransparency = 1,
        Text = label, TextColor3 = WHITE, TextSize = 13, Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
    }, row)
    local function paint()
        TweenService:Create(box, TweenInfo.new(0.15), {BackgroundColor3 = on[key] and ACCENT or OFFC}):Play()
    end
    paint()
    table.insert(listeners, function(k) if k == key then paint() end end)
    bind(row.MouseButton1Click, function() setOn(key, not on[key]) end)
end

-- Ползунок: тяни по полосе или нажми на число справа и впиши точное значение
local function addSlider(sec, label, key, min, max, step, cb)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, LayoutOrder = nextOrder(sec),
    }, sec)
    new("TextLabel", {
        Size = UDim2.new(1, -60, 0, 16), BackgroundTransparency = 1, Text = label,
        TextColor3 = WHITE, TextSize = 13, Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local valBox = new("TextBox", {
        Size = UDim2.fromOffset(56, 16), Position = UDim2.new(1, -56, 0, 0), BackgroundTransparency = 1,
        TextColor3 = ACCENT_LIGHT, TextSize = 13, Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Right, ClearTextOnFocus = true, Text = "",
    }, row)
    local hit = new("Frame", {
        Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 20), BackgroundTransparency = 1,
    }, row)
    local track = new("Frame", {
        Size = UDim2.new(1, 0, 0, 8), Position = UDim2.new(0, 0, 0.5, -4),
        BackgroundColor3 = OFFC, BorderSizePixel = 0,
    }, hit)
    corner(track, 4)
    local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0}, track)
    corner(fill, 4)

    local function show(v) valBox.Text = step < 1 and string.format("%.2f", v) or tostring(v) end
    local function setValue(v)
        v = math.clamp(math.floor(v / step + 0.5) * step, min, max)
        val[key] = v
        fill.Size = UDim2.fromScale((v - min) / (max - min), 1)
        show(v)
        if cb then cb(v) end
    end
    setters[key] = setValue
    setValue(val[key])

    bind(valBox.FocusLost, function()
        local n = tonumber(valBox.Text)
        if n then setValue(n) else show(val[key]) end
    end)

    local dragging = false
    local function fromX(x)
        local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        setValue(min + a * (max - min))
    end
    bind(hit.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            fromX(i.Position.X)
        end
    end)
    bind(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            fromX(i.Position.X)
        end
    end)
    bind(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

local function addButton(sec, label, color, fn)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = color, BorderSizePixel = 0,
        Text = label, TextColor3 = WHITE, TextSize = 13, Font = Enum.Font.GothamBold,
        LayoutOrder = nextOrder(sec), TextWrapped = true,
    }, sec)
    corner(b, 6)
    bind(b.MouseButton1Click, fn)
    return b
end

local function addTextBox(sec, placeholder)
    local box = new("TextBox", {
        Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = OFFC, BorderSizePixel = 0,
        PlaceholderText = placeholder, PlaceholderColor3 = Color3.fromRGB(130, 120, 160),
        Text = "", TextColor3 = WHITE, TextSize = 12, Font = Enum.Font.Gotham,
        ClearTextOnFocus = false, LayoutOrder = nextOrder(sec),
    }, sec)
    corner(box, 6)
    return box
end

local function addLabel(sec, text)
    return new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        Text = text, TextColor3 = ACCENT_LIGHT, TextSize = 12, Font = Enum.Font.Gotham,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrder(sec),
    }, sec)
end

-- ===== Вкладки Sheriff / Murderer =====
do
    local page = addTab("Sheriff")
    local col = addColumn(page, 0, 0, 1, 0)
    local aim = addSection(col, "SHERIFF  /  AIM ASSIST")
    addToggle(aim, "Camera aim assist (удерживать ПКМ)", "aimbot")
    addSlider(aim, "FOV radius (px)", "aimFov", 30, 500, 5)
    addSlider(aim, "Smoothness", "aimSmooth", 0.03, 1, 0.01)
    addLabel(aim, "FOV-круг показывает область захвата вокруг курсора. Это визуальное наведение камеры, не Silent Aim и не автоматический выстрел.")
    local trace = addSection(col, "BULLET TRACERS")
    addToggle(trace, "Показывать обнаруженные снаряды", "tracers")
    addSlider(trace, "Время отображения (сек.)", "tracerLife", 1, 20, 1)
    addLabel(trace, "Работает с видимыми объектами-снарядами в Workspace; мгновенные hitscan-выстрелы не создают объект для отслеживания.")

    local murderPage = addTab("Murderer")
    local mcol = addColumn(murderPage, 0, 0, 1, 0)
    local msec = addSection(mcol, "MURDERER  /  KNIFE TRACERS")
    addToggle(msec, "Показывать обнаруженные брошенные ножи", "tracers")
    addSlider(msec, "Время отображения (сек.)", "tracerLife", 1, 20, 1)
    addLabel(msec, "Отображение зависит от того, создаёт ли текущая версия игры видимый объект ножа в Workspace.")
end

-- ===== Вкладка Game =====
do
    local page = addTab("Game")
    local left = addColumn(page, 0, 0, 0.5, -4)
    local right = addColumn(page, 0.5, 4, 0.5, -4)

    local esp = addSection(left, "ESP")
    addToggle(esp, "ESP", "esp")
    addToggle(esp, "Убийца", "murderer")
    addToggle(esp, "Шериф", "sheriff")
    addToggle(esp, "Невинные", "innocent")
    addToggle(esp, "Выпавший пистолет", "gun")

    local pl = addSection(right, "Player")
    addToggle(pl, "WalkSpeed", "speed")
    addSlider(pl, "Speed value", "speed", 16, 150, 1)
    addToggle(pl, "JumpPower", "jump")
    addSlider(pl, "Jump value", "jump", 50, 250, 1)
    addToggle(pl, "Infinite Jump", "infjump")
    addToggle(pl, "Noclip (сквозь стены)", "noclip")
    addSlider(pl, "Скорость Noclip", "noclip", 16, 150, 1)

    local cam = addSection(right, "Camera")
    addToggle(cam, "FOV Changer", "fov")
    addSlider(cam, "FOV", "fov", 40, 120, 1)
end

-- ===== Вкладка Move: полёт, bunny hop, растяг, телепорт =====
do
    local STRETCH_NAME = "MM2HubStretch"
    local flyObjs, flyUp, flyDown = nil, false, false
    local statusMove

    local function msg(t) if statusMove then statusMove.Text = t end end
    api.msg = msg

    local flyBtns = new("Frame", {
        Size = UDim2.fromOffset(70, 124), Position = UDim2.new(1, -90, 0.5, -62),
        BackgroundTransparency = 1, Visible = false,
    }, gui)
    new("UIListLayout", {Padding = UDim.new(0, 8)}, flyBtns)

    local function isPress(i)
        return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
    end
    local function holdButton(text, setFlag)
        local b = new("TextButton", {
            Size = UDim2.fromOffset(70, 58), BackgroundColor3 = ACCENT, BackgroundTransparency = 0.2,
            BorderSizePixel = 0, Text = text, TextColor3 = WHITE, TextSize = 13,
            Font = Enum.Font.GothamBold, AutoButtonColor = false,
        }, flyBtns)
        corner(b, 10)
        bind(b.InputBegan, function(i) if isPress(i) then setFlag(true) end end)
        bind(b.InputEnded, function(i) if isPress(i) then setFlag(false) end end)
    end
    holdButton("ВВЕРХ", function(v) flyUp = v end)
    holdButton("ВНИЗ", function(v) flyDown = v end)

    local function stopFly()
        if flyObjs then
            for _, o in ipairs(flyObjs) do o:Destroy() end
            flyObjs = nil
            local h = hum()
            if h then h.AutoRotate = true end
        end
        flyUp, flyDown = false, false
        flyBtns.Visible = false
    end

    -- Полёт: джойстик или WASD двигает, наклон камеры задаёт набор высоты
    local function flyStep()
        if not on.fly then
            if flyObjs then stopFly() end
            return
        end
        local root, h = hrp(), hum()
        if not root or not h or h.Health <= 0 then return end
        if not flyObjs or not flyObjs[1].Parent then
            if flyObjs then stopFly() end
            local bv = new("BodyVelocity", {MaxForce = Vector3.new(1e9, 1e9, 1e9), Velocity = Vector3.zero}, root)
            local bg = new("BodyGyro", {MaxTorque = Vector3.new(1e9, 1e9, 1e9), P = 1e4}, root)
            flyObjs = {bv, bg}
            h.AutoRotate = false
            flyBtns.Visible = true
        end
        local cam = workspace.CurrentCamera
        local look = cam.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        local flatMag = flat.Magnitude
        local move = h.MoveDirection
        local vel = move * val.fly
        if flatMag > 0.05 and move.Magnitude > 0 then
            local forward = move:Dot(flat / flatMag)
            vel = vel + Vector3.yAxis * (forward * math.clamp(look.Y / flatMag, -3, 3) * val.fly)
        end
        if flyUp or UIS:IsKeyDown(Enum.KeyCode.Space) then vel = vel + Vector3.yAxis * val.fly end
        if flyDown or UIS:IsKeyDown(Enum.KeyCode.LeftShift) then vel = vel - Vector3.yAxis * val.fly end
        flyObjs[1].Velocity = vel
        if flatMag > 0.05 then
            flyObjs[2].CFrame = CFrame.lookAt(root.Position, root.Position + flat)
        end
    end

    -- Bunny hop: сам прыгает, пока ты идёшь, и держит скорость в воздухе
    local function hopStep()
        if not on.bhop or on.fly then return end
        local h, root = hum(), hrp()
        if not h or not root or h.Health <= 0 then return end
        local move = h.MoveDirection
        local grounded = h.FloorMaterial ~= Enum.Material.Air
        if grounded and (move.Magnitude > 0 or UIS:IsKeyDown(Enum.KeyCode.Space)) then
            h:ChangeState(Enum.HumanoidStateType.Jumping)
        elseif not grounded and move.Magnitude > 0 then
            local v = root.AssemblyLinearVelocity
            local dir = move.Unit * val.hop
            root.AssemblyLinearVelocity = Vector3.new(dir.X, v.Y, dir.Z)
        end
    end

    bind(RunService.Heartbeat, function()
        pcall(flyStep)
        pcall(hopStep)
    end)
    onUnload(stopFly)

    -- Растяг: сжимает камеру по вертикали после камеры игры
    pcall(function() RunService:UnbindFromRenderStep(STRETCH_NAME) end)
    RunService:BindToRenderStep(STRETCH_NAME, Enum.RenderPriority.Camera.Value + 1, function()
        if not on.stretch then return end
        local cam = workspace.CurrentCamera
        if cam then
            cam.CFrame = cam.CFrame * CFrame.new(0, 0, 0, 1, 0, 0, 0, val.stretch, 0, 0, 0, 1)
        end
    end)
    onUnload(function() pcall(function() RunService:UnbindFromRenderStep(STRETCH_NAME) end) end)

    -- Телепорт
    local saved
    local function teleportTo(pos)
        local c = lp.Character
        if not c then msg("Нет персонажа") return end
        local ok = pcall(function()
            local cur = c:GetPivot()
            c:PivotTo(CFrame.new(pos + Vector3.new(0, 3, 0)) * cur.Rotation)
        end)
        local root = hrp()
        if root then root.AssemblyLinearVelocity = Vector3.zero end
        msg(ok and "Телепорт выполнен" or "Не удалось телепортироваться")
    end

    api.tpToGun = function()
        local drop = workspace:FindFirstChild(GUN_DROP, true)
        if not drop then msg("Пистолет не найден") return end
        local ok, pos = pcall(function()
            if drop:IsA("PVInstance") then return drop:GetPivot().Position end
            local p = drop:FindFirstChildWhichIsA("BasePart", true)
            return p and p.Position
        end)
        if ok and pos then teleportTo(pos) else msg("У пистолета нет позиции") end
    end
    api.savePos = function()
        local c = lp.Character
        if c then saved = c:GetPivot() msg("Позиция сохранена") end
    end
    api.goPos = function()
        local c = lp.Character
        if not (c and saved) then msg("Сначала сохрани позицию") return end
        pcall(function() c:PivotTo(saved) end)
        local root = hrp()
        if root then root.AssemblyLinearVelocity = Vector3.zero end
        msg("Возврат выполнен")
    end

    bind(UIS.InputBegan, function(i, gp)
        if gp or not on.clicktp then return end
        local isClick = i.UserInputType == Enum.UserInputType.MouseButton1 and UIS:IsKeyDown(Enum.KeyCode.LeftControl)
        local isTap = i.UserInputType == Enum.UserInputType.Touch
        if not (isClick or isTap) then return end
        local cam = workspace.CurrentCamera
        if not cam then return end
        local ray = cam:ScreenPointToRay(i.Position.X, i.Position.Y)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {lp.Character}
        local res = workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
        if res then teleportTo(res.Position) end
    end)

    -- Интерфейс
    local page = addTab("Move")
    local mLeft = addColumn(page, 0, 0, 0.5, -4)
    local mRight = addColumn(page, 0.5, 4, 0.5, -4)

    local secFly = addSection(mLeft, "Полёт")
    addToggle(secFly, "Fly", "fly")
    addSlider(secFly, "Скорость полёта", "fly", 10, 200, 1)

    local secHop = addSection(mLeft, "Bunny Hop")
    addToggle(secHop, "Bunny Hop", "bhop")
    addSlider(secHop, "Скорость прыжков", "hop", 16, 120, 1)

    local secStretch = addSection(mLeft, "Растяг")
    addToggle(secStretch, "Stretch", "stretch")
    addSlider(secStretch, "Сжатие (1 = выкл.)", "stretch", 0.3, 1, 0.05)

    local secMsg = addSection(mLeft, "Статус")
    statusMove = addLabel(secMsg, "Готово.")

    local secTp = addSection(mRight, "Телепорт")
    addToggle(secTp, "Click TP (ПК: Ctrl+клик, телефон: тап)", "clicktp")
    addButton(secTp, "К выпавшему пистолету", ACCENT, api.tpToGun)
    addButton(secTp, "Сохранить позицию", Color3.fromRGB(70, 55, 120), api.savePos)
    addButton(secTp, "Вернуться на позицию", Color3.fromRGB(70, 55, 120), api.goPos)

    local listBox = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = nextOrder(secTp),
    }, secTp)
    new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, listBox)

    local function refreshPlayers()
        if not alive then return end
        for _, c in ipairs(listBox:GetChildren()) do
            if c:IsA("TextButton") then c:Destroy() end
        end
        local n = 0
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= lp then
                n = n + 1
                local b = new("TextButton", {
                    Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = OFFC, BorderSizePixel = 0,
                    Text = "К " .. plr.DisplayName, TextColor3 = WHITE, TextSize = 12,
                    Font = Enum.Font.GothamMedium, LayoutOrder = n,
                }, listBox)
                corner(b, 5)
                bind(b.MouseButton1Click, function()
                    local r = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
                    if r then teleportTo(r.Position) else msg(plr.Name .. ": нет персонажа") end
                end)
            end
        end
    end
    refreshPlayers()
    bind(Players.PlayerAdded, function() task.delay(0.5, refreshPlayers) end)
    bind(Players.PlayerRemoving, function() task.delay(0.2, refreshPlayers) end)
end

-- ===== Вкладка Skins: скины по ID и свои модели оружия (видны только тебе) =====
do
    local SKIN_FILE = "MM2Hub_skins.json"
    local skins = {Knife = {}, Gun = {}}   -- {name, mesh, texture}
    local selected = {Knife = nil, Gun = nil}

    local function trim(s) return ((s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
    local function normId(s)
        s = trim(s)
        if s == "" then return nil end
        if s:match("^%d+$") then return "rbxassetid://" .. s end
        if s:match("^rbxassetid://%d+$") then return s end
        return nil
    end

    local function saveSkins()
        if not writefile then return end
        pcall(function() writefile(SKIN_FILE, HttpService:JSONEncode(skins)) end)
    end

    if isfile and readfile and isfile(SKIN_FILE) then
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(SKIN_FILE)) end)
        if ok and type(data) == "table" then
            for _, w in ipairs(WEAPONS) do
                if type(data[w]) == "table" then
                    for _, s in ipairs(data[w]) do
                        if type(s) == "table" and type(s.name) == "string"
                            and (type(s.mesh) == "string" or type(s.texture) == "string") then
                            table.insert(skins[w], {name = s.name, mesh = s.mesh, texture = s.texture, image = type(s.image) == "string" and s.image or nil})
                        end
                    end
                end
            end
        end
    end

    local function meshObject(inst)
        if not inst then return nil end
        if inst:IsA("MeshPart") or inst:IsA("SpecialMesh") then return inst end
        if inst:IsA("BasePart") then return inst:FindFirstChildWhichIsA("SpecialMesh") end
    end
    -- Меняется один меш: Handle, а если его нет, то первый MeshPart/SpecialMesh внутри оружия.
    local function weaponMesh(tool)
        local o = meshObject(tool:FindFirstChild("Handle"))
        if o then return o end
        for _, d in ipairs(tool:GetDescendants()) do
            if d:IsA("MeshPart") or d:IsA("SpecialMesh") then return d end
        end
    end
    local function texProp(o) return o:IsA("MeshPart") and "TextureID" or "TextureId" end

    local originals = setmetatable({}, {__mode = "k"})
    local lastErr

    local function restoreObj(o)
        local orig = originals[o]
        if not orig then return end
        pcall(function() o.MeshId = orig.mesh end)
        pcall(function() o[texProp(o)] = orig.texture end)
        originals[o] = nil
    end
    local function skinRestoreAll()
        for o in pairs(originals) do restoreObj(o) end
    end
    local function applySkin(o, skin)
        if not originals[o] then originals[o] = {mesh = o.MeshId, texture = o[texProp(o)]} end
        if skin.mesh and o.MeshId ~= skin.mesh then
            local ok, err = pcall(function() o.MeshId = skin.mesh end)
            if not ok then lastErr = "MeshId не записывается: " .. tostring(err) end
        end
        if skin.texture and o[texProp(o)] ~= skin.texture then
            local ok, err = pcall(function() o[texProp(o)] = skin.texture end)
            if not ok then lastErr = "Texture не записывается: " .. tostring(err) end
        end
    end
    local function skinStep()
        for _, w in ipairs(WEAPONS) do
            local tool = findTool(w)
            local o = tool and weaponMesh(tool)
            if o then
                local skin = on.skins and selected[w] and skins[w][selected[w]]
                if skin then applySkin(o, skin) else restoreObj(o) end
            end
        end
    end
    onUnload(skinRestoreAll)

    local page = addTab("Skins")
    local sLeft = addColumn(page, 0, 0, 0.5, -4)
    local sRight = addColumn(page, 0.5, 4, 0.5, -4)

    local secState = addSection(sRight, "Статус")
    addToggle(secState, "Скины по ID включены", "skins")
    addToggle(secState, "Свои модели включены", "custom")
    local statusLbl = addLabel(secState, "Готово. Скины видны только тебе.")
    local function setStatus(t) statusLbl.Text = t end

    -- Список скинов по ID
    local lists = {}
    local function refreshList(w)
        local box = lists[w]
        for _, c in ipairs(box:GetChildren()) do
            if c:IsA("Frame") then c:Destroy() end
        end
        local entries = {{name = "Без скина", idx = nil}}
        for i, skin in ipairs(skins[w]) do table.insert(entries, {name = skin.name, image = skin.image, idx = i}) end
        for n, e in ipairs(entries) do
            local card = new("Frame", {
                Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1,
                LayoutOrder = n,
            }, box)
            local thumb = new("ImageLabel", {
                Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(0, 0, 0, 2),
                BackgroundColor3 = PANEL, BorderSizePixel = 0, Image = e.image or "",
                ScaleType = Enum.ScaleType.Fit,
            }, card)
            corner(thumb, 6)
            local b = new("TextButton", {
                Size = UDim2.new(1, -52, 1, 0), Position = UDim2.new(0, 52, 0, 0),
                BorderSizePixel = 0, Text = e.name, TextSize = 12,
                BackgroundColor3 = (selected[w] == e.idx) and ACCENT or OFFC, TextColor3 = WHITE,
                Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left,
            }, card)
            corner(b, 6)
            bind(b.MouseButton1Click, function()
                selected[w] = e.idx
                refreshList(w)
            end)
        end
    end

    local function insertSkin(w, name, mesh, tex, image)
        if name == "" then name = WEAPON_LABEL[w] .. " " .. (#skins[w] + 1) end
        table.insert(skins[w], {name = name, mesh = mesh, texture = tex, image = image})
        saveSkins()
        refreshList(w)
        setStatus("Добавлен: " .. name .. " (" .. WEAPON_LABEL[w] .. ")")
    end

    for _, w in ipairs(WEAPONS) do
        local sec = addSection(sLeft, "Скины по ID: " .. WEAPON_LABEL[w]:lower())
        local box = new("Frame", {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1, LayoutOrder = nextOrder(sec),
        }, sec)
        new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, box)
        lists[w] = box
        addButton(sec, "Удалить выбранный", Color3.fromRGB(110, 40, 70), function()
            local i = selected[w]
            if not i then return end
            table.remove(skins[w], i)
            selected[w] = nil
            saveSkins()
            refreshList(w)
            setStatus("Скин удалён")
        end)
        refreshList(w)
    end

    -- Добавление по ID вручную
    local secAdd = addSection(sRight, "Добавить по ID")
    local nameBox = addTextBox(secAdd, "Название")
    local meshBox = addTextBox(secAdd, "MeshId (число)")
    local texBox = addTextBox(secAdd, "TextureId (число)")
    local imageBox = addTextBox(secAdd, "ImageId для фото (число)")
    local function addManual(w)
        local mRaw, tRaw, iRaw = trim(meshBox.Text), trim(texBox.Text), trim(imageBox.Text)
        local mesh, tex, image = normId(mRaw), normId(tRaw), normId(iRaw)
        if (mRaw ~= "" and not mesh) or (tRaw ~= "" and not tex) or (iRaw ~= "" and not image) then
            setStatus("ID: число или rbxassetid://число")
            return
        end
        if not mesh and not tex then setStatus("Укажи MeshId или TextureId") return end
        insertSkin(w, trim(nameBox.Text), mesh, tex, image)
    end
    addButton(secAdd, "Добавить на нож", ACCENT, function() addManual("Knife") end)
    addButton(secAdd, "Добавить на пистолет", ACCENT, function() addManual("Gun") end)

    -- Захват вида оружия
    local secCap = addSection(sRight, "Взять вид оружия")
    local capName = addTextBox(secCap, "Название (необязательно)")
    local function captureFrom(tool, name)
        local o = weaponMesh(tool)
        if not o then setStatus(tool.Name .. ": нет MeshPart/SpecialMesh") return false end
        local orig = originals[o] -- чтобы не захватить уже подменённый вид
        local mesh = orig and orig.mesh or o.MeshId
        local tex = orig and orig.texture or o[texProp(o)]
        if mesh == "" and tex == "" then setStatus(tool.Name .. ": пустые MeshId и Texture") return false end
        insertSkin(tool.Name, name, mesh ~= "" and mesh or nil, tex ~= "" and tex or nil)
        return true
    end
    addButton(secCap, "С моего оружия", ACCENT, function()
        local got = false
        for _, w in ipairs(WEAPONS) do
            local tool = findTool(w)
            if tool and captureFrom(tool, trim(capName.Text)) then got = true end
        end
        if not got then setStatus("Нож/пистолет не найден у тебя") end
    end)
    local plrBox = addTextBox(secCap, "Ник игрока")
    addButton(secCap, "С оружия игрока", ACCENT, function()
        local q = trim(plrBox.Text):lower()
        if q == "" then setStatus("Введи ник") return end
        local target
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Name:lower():find(q, 1, true) or p.DisplayName:lower():find(q, 1, true) then target = p break end
        end
        if not target or not target.Character then setStatus("Игрок не найден") return end
        local got = false
        for _, w in ipairs(WEAPONS) do
            local tool = target.Character:FindFirstChild(w) -- только то, что в руках у игрока
            if tool and captureFrom(tool, trim(capName.Text)) then got = true end
        end
        if not got then setStatus("У игрока в руках нет ножа/пистолета") end
    end)

    task.spawn(function()
        while alive do
            pcall(skinStep)
            if lastErr then setStatus(lastErr) lastErr = nil end
            task.wait(0.5)
        end
    end)

    -- ===== Свои модели оружия, собранные из деталей =====
    local TAG = "MM2HubCustom"
    local METAL, NEON = Enum.Material.Metal, Enum.Material.Neon
    local GRIP, STEEL = Color3.fromRGB(25, 25, 35), Color3.fromRGB(80, 80, 95)

    -- Длинная ось модели = локальная Y. Если у оружия ось другая, поверни кнопками X/Y/Z 90°.
    local function knifeDesign(name, blade, len, width)
        return {name = name, parts = {
            {size = Vector3.new(0.3, 1.1, 0.3), pos = Vector3.new(0, 0, 0), color = GRIP, material = METAL},
            {size = Vector3.new(1.1, 0.2, 0.45), pos = Vector3.new(0, 0.65, 0), color = STEEL, material = METAL},
            {size = Vector3.new(0.12, len, width), pos = Vector3.new(0, 0.75 + len / 2, 0), color = blade, material = NEON},
            {size = Vector3.new(0.12, width * 0.75, width * 0.75), pos = Vector3.new(0, 0.75 + len, 0),
                rot = Vector3.new(math.rad(45), 0, 0), color = blade, material = NEON},
        }}
    end
    local function gunDesign(name, body, glow, barrel)
        return {name = name, parts = {
            {size = Vector3.new(0.35, 0.5, 1.25), pos = Vector3.new(0, 0.35, -0.275), color = GRIP, material = METAL},
            {size = Vector3.new(0.4, 1.8, 0.5), pos = Vector3.new(0, 1.1, 0.4), color = body, material = METAL},
            {size = Vector3.new(0.42, 1.4, 0.1), pos = Vector3.new(0, 1.1, 0.65), color = glow, material = NEON},
            {size = Vector3.new(0.2, barrel, 0.2), pos = Vector3.new(0, 2 + barrel / 2, 0.45), color = body, material = METAL},
            {size = Vector3.new(0.26, 0.15, 0.26), pos = Vector3.new(0, 2 + barrel, 0.45), color = glow, material = NEON},
        }}
    end

    local designs = {
        Knife = {
            knifeDesign("Neon Blade", Color3.fromRGB(0, 230, 255), 2.8, 0.5),
            knifeDesign("Crimson Dagger", Color3.fromRGB(255, 40, 70), 1.8, 0.45),
            knifeDesign("Void Sword", Color3.fromRGB(190, 80, 255), 3.6, 0.6),
            knifeDesign("Gold Blade", Color3.fromRGB(255, 205, 60), 2.6, 0.5),
            knifeDesign("Toxic Dagger", Color3.fromRGB(90, 255, 90), 1.9, 0.45),
            knifeDesign("Ice Shard", Color3.fromRGB(170, 235, 255), 2.4, 0.5),
            knifeDesign("Pink Blade", Color3.fromRGB(255, 110, 200), 2.5, 0.5),
            knifeDesign("Shadow Blade", Color3.fromRGB(60, 60, 80), 2.8, 0.5),
            knifeDesign("Fire Sword", Color3.fromRGB(255, 120, 20), 3.4, 0.6),
            knifeDesign("Mini Knife", Color3.fromRGB(240, 240, 255), 1.2, 0.35),
            {name = "Katana", parts = {
                {size = Vector3.new(0.3, 1.5, 0.3), pos = Vector3.new(0, 0, 0), color = GRIP, material = METAL},
                {size = Vector3.new(0.8, 0.12, 0.8), pos = Vector3.new(0, 0.8, 0), color = Color3.fromRGB(190, 150, 40), material = METAL},
                {size = Vector3.new(0.1, 3.4, 0.35), pos = Vector3.new(0, 2.56, 0), color = Color3.fromRGB(215, 220, 235), material = METAL},
                {size = Vector3.new(0.12, 3.4, 0.06), pos = Vector3.new(0, 2.56, 0.16), color = Color3.fromRGB(255, 80, 80), material = NEON},
                {size = Vector3.new(0.1, 0.25, 0.25), pos = Vector3.new(0, 4.26, 0), rot = Vector3.new(math.rad(45), 0, 0),
                    color = Color3.fromRGB(215, 220, 235), material = METAL},
            }},
            {name = "Double Blade", parts = {
                {size = Vector3.new(0.3, 1.4, 0.3), pos = Vector3.new(0, 0, 0), color = GRIP, material = METAL},
                {size = Vector3.new(0.7, 0.15, 0.4), pos = Vector3.new(0, 0.75, 0), color = STEEL, material = METAL},
                {size = Vector3.new(0.7, 0.15, 0.4), pos = Vector3.new(0, -0.75, 0), color = STEEL, material = METAL},
                {size = Vector3.new(0.12, 2.2, 0.45), pos = Vector3.new(0, 1.9, 0), color = Color3.fromRGB(255, 60, 200), material = NEON},
                {size = Vector3.new(0.12, 0.34, 0.34), pos = Vector3.new(0, 3, 0), rot = Vector3.new(math.rad(45), 0, 0),
                    color = Color3.fromRGB(255, 60, 200), material = NEON},
                {size = Vector3.new(0.12, 2.2, 0.45), pos = Vector3.new(0, -1.9, 0), color = Color3.fromRGB(255, 60, 200), material = NEON},
                {size = Vector3.new(0.12, 0.34, 0.34), pos = Vector3.new(0, -3, 0), rot = Vector3.new(math.rad(45), 0, 0),
                    color = Color3.fromRGB(255, 60, 200), material = NEON},
            }},
        },
        Gun = {
            gunDesign("Neon Pistol", Color3.fromRGB(35, 35, 48), Color3.fromRGB(0, 230, 255), 0.9),
            gunDesign("Raygun", Color3.fromRGB(215, 215, 225), Color3.fromRGB(80, 255, 120), 1.3),
            gunDesign("Crimson Gun", Color3.fromRGB(40, 20, 28), Color3.fromRGB(255, 40, 70), 1.0),
            gunDesign("Gold Revolver", Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 120, 0), 0.9),
            gunDesign("Toxic Gun", Color3.fromRGB(30, 50, 30), Color3.fromRGB(90, 255, 90), 1.1),
            gunDesign("Ice Pistol", Color3.fromRGB(190, 230, 250), Color3.fromRGB(0, 170, 255), 1.0),
            gunDesign("Pink Blaster", Color3.fromRGB(60, 30, 55), Color3.fromRGB(255, 110, 200), 1.2),
            gunDesign("Shadow Pistol", Color3.fromRGB(20, 20, 28), Color3.fromRGB(190, 80, 255), 1.0),
            gunDesign("Long Sniper", Color3.fromRGB(45, 45, 55), Color3.fromRGB(255, 60, 60), 2.4),
            gunDesign("Tiny Derringer", Color3.fromRGB(200, 200, 210), Color3.fromRGB(255, 255, 255), 0.5),
        },
    }
    local sel = {Knife = nil, Gun = nil}
    local orient = {Knife = {rx = 0, ry = 0, rz = 0, off = 0}, Gun = {rx = 0, ry = 0, rz = 0, off = 0}}

    local built = setmetatable({}, {__mode = "k"})  -- tool -> {sig, parts}
    local hidden = setmetatable({}, {__mode = "k"}) -- исходная часть -> её Transparency

    local function removeCustom(tool)
        local b = built[tool]
        if b then for _, p in ipairs(b.parts) do p:Destroy() end built[tool] = nil end
        for part, tr in pairs(hidden) do
            if part.Parent and part:IsDescendantOf(tool) then part.Transparency = tr end
            if not part.Parent or part:IsDescendantOf(tool) then hidden[part] = nil end
        end
    end

    local function handleOf(tool)
        local h = tool:FindFirstChild("Handle")
        if h and h:IsA("BasePart") then return h end
        for _, d in ipairs(tool:GetDescendants()) do
            if d:IsA("BasePart") and not d:GetAttribute(TAG) then return d end
        end
    end

    local function buildCustom(tool, w, idx, sig)
        local handle = handleOf(tool)
        if not handle then setStatus(tool.Name .. ": нет детали, к которой приклеить модель") return end
        local o = orient[w]
        local base = CFrame.Angles(math.rad(o.rx), math.rad(o.ry), math.rad(o.rz)) * CFrame.new(0, o.off, 0)
        local parts = {}
        for _, spec in ipairs(designs[w][idx].parts) do
            local p = Instance.new("Part")
            p.Name = "MM2HubPart"
            p.Size, p.Color, p.Material = spec.size, spec.color, spec.material
            p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
            p.Massless, p.CastShadow, p.Anchored = true, false, false
            p:SetAttribute(TAG, true)
            local r = spec.rot or Vector3.zero
            local wd = Instance.new("Weld")
            wd.Part0, wd.Part1 = handle, p
            wd.C0 = base * CFrame.new(spec.pos) * CFrame.Angles(r.X, r.Y, r.Z)
            wd.Parent = p
            p.Parent = tool
            table.insert(parts, p)
        end
        built[tool] = {sig = sig, parts = parts}
    end

    local function hideOriginals(tool)
        for _, d in ipairs(tool:GetDescendants()) do
            if d:IsA("BasePart") and not d:GetAttribute(TAG) then
                if hidden[d] == nil then hidden[d] = d.Transparency end
                d.Transparency = 1
            end
        end
    end

    local function customStep()
        for _, w in ipairs(WEAPONS) do
            local tool = findTool(w)
            if tool then
                local idx = on.custom and sel[w]
                local b = built[tool]
                if idx then
                    local o = orient[w]
                    local sig = table.concat({idx, o.rx, o.ry, o.rz, o.off}, ":")
                    if not b or b.sig ~= sig or not b.parts[1] or not b.parts[1].Parent then
                        removeCustom(tool)
                        buildCustom(tool, w, idx, sig)
                    end
                    hideOriginals(tool)
                elseif b then
                    removeCustom(tool)
                end
            end
        end
    end

    onUnload(function()
        local tools = {}
        for tool in pairs(built) do table.insert(tools, tool) end
        for _, tool in ipairs(tools) do removeCustom(tool) end
        for part, tr in pairs(hidden) do
            if part.Parent then part.Transparency = tr end
            hidden[part] = nil
        end
    end)

    task.spawn(function()
        while alive do
            pcall(customStep)
            task.wait(0.5)
        end
    end)

    local function addRow(sec, items)
        local row = new("Frame", {Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = nextOrder(sec)}, sec)
        new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4)}, row)
        for _, it in ipairs(items) do
            local b = new("TextButton", {
                Size = UDim2.new(1 / #items, -4, 1, 0), BackgroundColor3 = OFFC, BorderSizePixel = 0,
                Text = it[1], TextColor3 = WHITE, TextSize = 11, Font = Enum.Font.GothamBold,
            }, row)
            corner(b, 5)
            bind(b.MouseButton1Click, it[2])
        end
    end

    local boxes = {}
    local function refreshCustom(w)
        local box = boxes[w]
        for _, c in ipairs(box:GetChildren()) do
            if c:IsA("TextButton") then c:Destroy() end
        end
        local entries = {{name = "Оригинал", idx = nil}}
        for i, d in ipairs(designs[w]) do table.insert(entries, {name = d.name, idx = i}) end
        for n, e in ipairs(entries) do
            local b = new("TextButton", {
                Size = UDim2.new(1, 0, 0, 24), BorderSizePixel = 0, Text = e.name, TextSize = 12,
                BackgroundColor3 = (sel[w] == e.idx) and ACCENT or OFFC, TextColor3 = WHITE,
                Font = Enum.Font.GothamMedium, LayoutOrder = n,
            }, box)
            corner(b, 5)
            bind(b.MouseButton1Click, function()
                sel[w] = e.idx
                refreshCustom(w)
                pcall(customStep)
            end)
        end
    end

    for _, w in ipairs(WEAPONS) do
        local sec = addSection(sLeft, "Свой " .. WEAPON_LABEL[w]:lower())
        local box = new("Frame", {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1, LayoutOrder = nextOrder(sec),
        }, sec)
        new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, box)
        boxes[w] = box
        refreshCustom(w)
        local function turn(axis)
            local o = orient[w]
            o[axis] = (o[axis] + 90) % 360
            setStatus(WEAPON_LABEL[w] .. ": поворот " .. o.rx .. "/" .. o.ry .. "/" .. o.rz)
            pcall(customStep)
        end
        local function shift(d)
            orient[w].off = math.clamp(orient[w].off + d, -5, 5)
            setStatus(WEAPON_LABEL[w] .. ": сдвиг " .. orient[w].off)
            pcall(customStep)
        end
        addRow(sec, {{"X 90°", function() turn("rx") end}, {"Y 90°", function() turn("ry") end}, {"Z 90°", function() turn("rz") end}})
        addRow(sec, {{"Сдвиг +", function() shift(0.5) end}, {"Сдвиг -", function() shift(-0.5) end},
            {"Сброс", function() orient[w] = {rx = 0, ry = 0, rz = 0, off = 0} pcall(customStep) end}})
    end
end

-- ===== Вкладка Visual: курсор, облака, невидимость =====
do
    local function addChoices(sec, names, initial, onPick)
        local holder = new("Frame", {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1, LayoutOrder = nextOrder(sec),
        }, sec)
        new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, holder)
        local btns, current = {}, initial
        local function paint()
            for n, b in pairs(btns) do b.BackgroundColor3 = (n == current) and ACCENT or OFFC end
        end
        for i, n in ipairs(names) do
            local b = new("TextButton", {
                Size = UDim2.new(1, 0, 0, 24), BorderSizePixel = 0, Text = n, TextSize = 12,
                TextColor3 = WHITE, Font = Enum.Font.GothamMedium, BackgroundColor3 = OFFC, LayoutOrder = i,
            }, holder)
            corner(b, 5)
            btns[n] = b
            bind(b.MouseButton1Click, function()
                current = n
                paint()
                onPick(n)
            end)
        end
        paint()
    end

    local function addSwatches(sec, colors, onPick)
        local holder = new("Frame", {Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = nextOrder(sec)}, sec)
        new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4)}, holder)
        for _, c in ipairs(colors) do
            local b = new("TextButton", {Size = UDim2.fromOffset(22, 22), BackgroundColor3 = c, BorderSizePixel = 0, Text = ""}, holder)
            corner(b, 11)
            new("UIStroke", {Color = WHITE, Thickness = 1, Transparency = 0.5}, b)
            bind(b.MouseButton1Click, function() onPick(c) end)
        end
    end

    -- Курсор: рисуется кадрами GUI, системный курсор прячется, пока включено
    local cursorRoot = new("Frame", {Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, Visible = false}, curGui)
    local cursorStyle, cursorColor = "Точка", Color3.fromRGB(255, 255, 255)
    local origIcon = UIS.MouseIconEnabled

    local function buildCursor()
        cursorRoot:ClearAllChildren()
        local s, c = val.cursorSize, cursorColor
        local center = Vector2.new(0.5, 0.5)
        if cursorStyle == "Точка" then
            local f = new("Frame", {Size = UDim2.fromOffset(s, s), AnchorPoint = center, BackgroundColor3 = c, BorderSizePixel = 0}, cursorRoot)
            corner(f, s)
            new("UIStroke", {Color = Color3.new(0, 0, 0), Thickness = 1}, f)
        elseif cursorStyle == "Кольцо" then
            local f = new("Frame", {Size = UDim2.fromOffset(s * 1.6, s * 1.6), AnchorPoint = center, BackgroundTransparency = 1, BorderSizePixel = 0}, cursorRoot)
            corner(f, s * 2)
            new("UIStroke", {Color = c, Thickness = 2}, f)
        elseif cursorStyle == "Крест" then
            new("Frame", {Size = UDim2.fromOffset(s * 2, 2), AnchorPoint = center, BackgroundColor3 = c, BorderSizePixel = 0}, cursorRoot)
            new("Frame", {Size = UDim2.fromOffset(2, s * 2), AnchorPoint = center, BackgroundColor3 = c, BorderSizePixel = 0}, cursorRoot)
        else -- Ромб
            local f = new("Frame", {Size = UDim2.fromOffset(s, s), AnchorPoint = center, Rotation = 45, BackgroundColor3 = c, BorderSizePixel = 0}, cursorRoot)
            new("UIStroke", {Color = Color3.new(0, 0, 0), Thickness = 1}, f)
        end
    end
    buildCursor()

    bind(RunService.RenderStepped, function()
        if on.cursor and UIS.MouseEnabled then
            local p = UIS:GetMouseLocation()
            cursorRoot.Position = UDim2.fromOffset(p.X, p.Y)
            cursorRoot.Visible = true
            UIS.MouseIconEnabled = false
        elseif cursorRoot.Visible then
            cursorRoot.Visible = false
            UIS.MouseIconEnabled = origIcon
        end
    end)
    onUnload(function() UIS.MouseIconEnabled = origIcon end)

    -- Облака и локальные цветовые темы неба; исходное освещение восстанавливается при выгрузке.
    local cloudColor = Color3.fromRGB(255, 255, 255)
    local cloud = {obj = nil, created = false, orig = nil}
    local skyTheme = "Стандарт"
    local lightingOriginal = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        FogColor = Lighting.FogColor,
        FogStart = Lighting.FogStart,
        FogEnd = Lighting.FogEnd,
        ClockTime = Lighting.ClockTime,
        Brightness = Lighting.Brightness,
    }
    local skyThemes = {
        ["Стандарт"] = {ambient = Color3.fromRGB(128, 128, 128), outdoor = Color3.fromRGB(128, 128, 128), fog = Color3.fromRGB(190, 205, 225), clock = 14, brightness = 2},
        ["Аниме"] = {ambient = Color3.fromRGB(185, 175, 235), outdoor = Color3.fromRGB(155, 190, 245), fog = Color3.fromRGB(180, 205, 255), clock = 15, brightness = 2.4},
        ["Сакура"] = {ambient = Color3.fromRGB(235, 180, 210), outdoor = Color3.fromRGB(245, 190, 220), fog = Color3.fromRGB(255, 205, 225), clock = 16, brightness = 2.2},
        ["Закат аниме"] = {ambient = Color3.fromRGB(245, 145, 115), outdoor = Color3.fromRGB(255, 170, 125), fog = Color3.fromRGB(255, 155, 125), clock = 18, brightness = 2},
        ["Лунная ночь"] = {ambient = Color3.fromRGB(65, 75, 130), outdoor = Color3.fromRGB(45, 55, 105), fog = Color3.fromRGB(65, 80, 145), clock = 0, brightness = 1.2},
        ["Аврора"] = {ambient = Color3.fromRGB(90, 175, 180), outdoor = Color3.fromRGB(65, 145, 165), fog = Color3.fromRGB(90, 190, 190), clock = 21, brightness = 1.7},
    }
    local function applySkyTheme(name)
        local t = skyThemes[name]
        if not t then return end
        skyTheme = name
        Lighting.Ambient = t.ambient
        Lighting.OutdoorAmbient = t.outdoor
        Lighting.FogColor = t.fog
        Lighting.FogStart = 0
        Lighting.FogEnd = 100000
        Lighting.ClockTime = t.clock
        Lighting.Brightness = t.brightness
    end

    local function cloudsRestore()
        local c = cloud.obj
        if c and c.Parent then
            if cloud.created then
                c:Destroy()
            elseif cloud.orig then
                for k, v in pairs(cloud.orig) do c[k] = v end
            end
        end
        cloud.obj, cloud.created, cloud.orig = nil, false, nil
    end

    local function cloudsStep()
        local terrain = workspace:FindFirstChildOfClass("Terrain")
        if not terrain then return end
        if not on.clouds then
            if cloud.obj then cloudsRestore() end
            return
        end
        local c = cloud.obj
        if not c or not c.Parent then
            c = terrain:FindFirstChildOfClass("Clouds")
            cloud.created = false
            if not c then
                c = Instance.new("Clouds")
                c.Parent = terrain
                cloud.created = true
            end
            cloud.obj = c
            cloud.orig = {Enabled = c.Enabled, Cover = c.Cover, Density = c.Density, Color = c.Color}
        end
        c.Enabled = true
        c.Cover = val.cover
        c.Density = val.density
        c.Color = cloudColor
    end
    bind(RunService.Heartbeat, function() pcall(cloudsStep) end)
    onUnload(cloudsRestore)
    onUnload(function()
        for k, v in pairs(lightingOriginal) do
            pcall(function() Lighting[k] = v end)
        end
    end)

    local page = addTab("Visual")
    local vLeft = addColumn(page, 0, 0, 0.5, -4)
    local vRight = addColumn(page, 0.5, 4, 0.5, -4)

    local secCur = addSection(vLeft, "Курсор")
    addToggle(secCur, "Свой курсор (только ПК)", "cursor")
    addChoices(secCur, {"Точка", "Кольцо", "Крест", "Ромб"}, cursorStyle, function(n) cursorStyle = n buildCursor() end)
    addSwatches(secCur, {
        Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 60, 60), Color3.fromRGB(60, 220, 100),
        Color3.fromRGB(0, 200, 255), Color3.fromRGB(190, 80, 255), Color3.fromRGB(255, 220, 0),
    }, function(c) cursorColor = c buildCursor() end)
    addSlider(secCur, "Размер", "cursorSize", 6, 40, 1, function() buildCursor() end)

    local secCl = addSection(vRight, "Облака")
    addToggle(secCl, "Менять облака", "clouds")
    addLabel(secCl, "Темы неба")
    local themeNames = {"Стандарт", "Аниме", "Сакура", "Закат аниме", "Лунная ночь", "Аврора"}
    addChoices(secCl, themeNames, skyTheme, function(name)
        applySkyTheme(name)
        setOn("clouds", true)
    end)
    local presets = {
        {"Ясно", 0, 0.3, Color3.fromRGB(255, 255, 255)},
        {"Обычные", 0.5, 0.7, Color3.fromRGB(255, 255, 255)},
        {"Гроза", 1, 1, Color3.fromRGB(70, 70, 85)},
        {"Розовые", 0.7, 0.8, Color3.fromRGB(255, 170, 215)},
        {"Закат", 0.65, 0.85, Color3.fromRGB(255, 140, 70)},
    }
    local presetNames = {}
    for _, p in ipairs(presets) do table.insert(presetNames, p[1]) end
    addChoices(secCl, presetNames, nil, function(n)
        for _, p in ipairs(presets) do
            if p[1] == n then
                cloudColor = p[4]
                setters.cover(p[2])
                setters.density(p[3])
            end
        end
        setOn("clouds", true)
    end)
    addSlider(secCl, "Покрытие", "cover", 0, 1, 0.05)
    addSlider(secCl, "Плотность", "density", 0, 1, 0.05)
    addSwatches(secCl, {
        Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 170, 215), Color3.fromRGB(255, 140, 70),
        Color3.fromRGB(120, 190, 255), Color3.fromRGB(120, 255, 160), Color3.fromRGB(70, 70, 85),
    }, function(c) cloudColor = c end)

    local secInv = addSection(vRight, "Невидимость")
    addToggle(secInv, "Невидимость (только для тебя)", "invis")
    addLabel(secInv, "Другие игроки тебя по-прежнему видят.")
end

-- ===== Вкладка Binds: клавиши и экранные кнопки =====
do
    local BIND_FILE = "MM2Hub_binds.json"
    local keys = {}  -- id -> Enum.KeyCode
    local listening
    local bindBtns = {}

    local function toggler(k) return function() setOn(k, not on[k]) end end
    local actions = {
        {id = "fly", name = "Fly", fn = toggler("fly")},
        {id = "noclip", name = "Noclip", fn = toggler("noclip")},
        {id = "bhop", name = "Bunny Hop", fn = toggler("bhop")},
        {id = "speed", name = "WalkSpeed", fn = toggler("speed")},
        {id = "infjump", name = "Infinite Jump", fn = toggler("infjump")},
        {id = "invis", name = "Невидимость", fn = toggler("invis")},
        {id = "esp", name = "ESP", fn = toggler("esp")},
        {id = "clicktp", name = "Click TP", fn = toggler("clicktp")},
        {id = "tpgun", name = "ТП к пистолету", fn = function() api.tpToGun() end},
        {id = "savepos", name = "Сохранить позицию", fn = function() api.savePos() end},
        {id = "gopos", name = "Вернуться на позицию", fn = function() api.goPos() end},
    }

    local function saveBinds()
        if not writefile then return end
        local out = {}
        for id, k in pairs(keys) do out[id] = k.Name end
        pcall(function() writefile(BIND_FILE, HttpService:JSONEncode(out)) end)
    end
    if isfile and readfile and isfile(BIND_FILE) then
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(BIND_FILE)) end)
        if ok and type(data) == "table" then
            for _, a in ipairs(actions) do
                local name = data[a.id]
                if type(name) == "string" then
                    local okk, kc = pcall(function() return Enum.KeyCode[name] end)
                    if okk and kc then keys[a.id] = kc end
                end
            end
        end
    end

    local function btnText(id)
        if listening == id then return "нажми..." end
        return keys[id] and keys[id].Name or "—"
    end

    bind(UIS.InputBegan, function(i, gp)
        if i.UserInputType ~= Enum.UserInputType.Keyboard then return end
        if listening then
            local id = listening
            listening = nil
            if i.KeyCode == Enum.KeyCode.Escape then
                keys[id] = nil
            elseif i.KeyCode == Enum.KeyCode.RightControl then
                api.msg("RightControl занят: он скрывает меню")
            elseif i.KeyCode ~= Enum.KeyCode.Unknown then
                keys[id] = i.KeyCode
            end
            bindBtns[id].Text = btnText(id)
            saveBinds()
            return
        end
        if gp then return end
        for _, a in ipairs(actions) do
            if keys[a.id] == i.KeyCode then pcall(a.fn) end
        end
    end)

    local page = addTab("Binds")
    local bLeft = addColumn(page, 0, 0, 0.5, -4)
    local bRight = addColumn(page, 0.5, 4, 0.5, -4)

    local secBinds = addSection(bLeft, "Клавиши (ПК)")
    addLabel(secBinds, "Нажми кнопку справа, потом нужную клавишу. Escape очищает.")
    for _, a in ipairs(actions) do
        local row = new("Frame", {Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = nextOrder(secBinds)}, secBinds)
        new("TextLabel", {
            Size = UDim2.new(1, -64, 1, 0), BackgroundTransparency = 1, Text = a.name,
            TextColor3 = WHITE, TextSize = 12, Font = Enum.Font.GothamMedium,
            TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
        }, row)
        local b = new("TextButton", {
            Size = UDim2.fromOffset(60, 22), Position = UDim2.new(1, -60, 0.5, -11),
            BackgroundColor3 = OFFC, BorderSizePixel = 0, Text = btnText(a.id),
            TextColor3 = ACCENT_LIGHT, TextSize = 11, Font = Enum.Font.GothamBold,
        }, row)
        corner(b, 5)
        bindBtns[a.id] = b
        bind(b.MouseButton1Click, function()
            listening = a.id
            b.Text = btnText(a.id)
        end)
    end

    -- Экранные кнопки для телефона
    local quick = new("Frame", {
        Size = UDim2.fromOffset(64, 0), AutomaticSize = Enum.AutomaticSize.Y,
        Position = UDim2.new(0, 10, 0.5, -90), BackgroundTransparency = 1, Visible = false,
    }, gui)
    new("UIListLayout", {Padding = UDim.new(0, 6)}, quick)
    table.insert(listeners, function(k) if k == "quick" then quick.Visible = on.quick end end)

    local function quickBtn(label, key, fn)
        local b = new("TextButton", {
            Size = UDim2.fromOffset(64, 34), BorderSizePixel = 0, Text = label, TextSize = 12,
            Font = Enum.Font.GothamBold, TextColor3 = WHITE, BackgroundColor3 = OFFC,
        }, quick)
        corner(b, 8)
        new("UIStroke", {Color = ACCENT, Thickness = 1}, b)
        if key then
            local function paint() b.BackgroundColor3 = on[key] and ACCENT or OFFC end
            paint()
            table.insert(listeners, function(k) if k == key then paint() end end)
        end
        bind(b.MouseButton1Click, fn)
    end
    quickBtn("Fly", "fly", toggler("fly"))
    quickBtn("Noclip", "noclip", toggler("noclip"))
    quickBtn("Невидим.", "invis", toggler("invis"))
    quickBtn("ТП пист.", nil, function() api.tpToGun() end)
    quickBtn("Save", nil, function() api.savePos() end)
    quickBtn("Back", nil, function() api.goPos() end)

    local secQuick = addSection(bRight, "Экранные кнопки")
    addToggle(secQuick, "Показать кнопки слева", "quick")
    addLabel(secQuick, "Для телефона: Fly, Noclip, невидимость, телепорт к пистолету, сохранить и вернуться.")
end

-- ===== Вкладка Settings =====
do
    local page = addTab("Settings")
    local col = addColumn(page, 0, 0, 1, 0)
    local secWin = addSection(col, "Оформление меню")
    addSlider(secWin, "Прозрачность окна", "alpha", 0, 0.6, 0.05, function(v) main.BackgroundTransparency = v end)

    local function applyTheme(accent, light, panel, off)
        local oldAccent, oldLight, oldPanel, oldOff = ACCENT, ACCENT_LIGHT, PANEL, OFFC
        ACCENT, ACCENT_LIGHT, PANEL, OFFC = accent, light, panel, off
        for _, obj in ipairs(gui:GetDescendants()) do
            if obj:IsA("UIStroke") then
                if obj.Color == oldAccent then obj.Color = accent end
            elseif obj:IsA("TextLabel") or obj:IsA("TextButton") then
                if obj.TextColor3 == oldLight then obj.TextColor3 = light end
                if obj:IsA("TextButton") and obj.BackgroundColor3 == oldAccent then obj.BackgroundColor3 = accent end
            elseif obj:IsA("Frame") then
                if obj.BackgroundColor3 == oldPanel then obj.BackgroundColor3 = panel end
                if obj.BackgroundColor3 == oldOff then obj.BackgroundColor3 = off end
                if obj.BackgroundColor3 == oldAccent then obj.BackgroundColor3 = accent end
            end
        end
        for _, b in pairs(tabButtons) do
            b.TextColor3 = light
            b.BackgroundColor3 = panel
            local line = b:FindFirstChild("Underline")
            if line then line.BackgroundColor3 = accent end
        end
        for _, b in ipairs(gui:GetDescendants()) do
            if b:IsA("TextButton") and b.Text == "M" then b.BackgroundColor3 = accent end
        end
        if fovStroke then fovStroke.Color = accent end
    end
    local themes = addSection(col, "Цветовая тема")
    addButton(themes, "Фиолетовая", ACCENT, function() applyTheme(Color3.fromRGB(160,95,240), Color3.fromRGB(205,170,255), Color3.fromRGB(44,32,80), Color3.fromRGB(28,20,52)) end)
    addButton(themes, "Синяя", Color3.fromRGB(65,145,255), function() applyTheme(Color3.fromRGB(65,145,255), Color3.fromRGB(170,210,255), Color3.fromRGB(25,45,75), Color3.fromRGB(15,28,48)) end)
    addButton(themes, "Красная", Color3.fromRGB(235,75,90), function() applyTheme(Color3.fromRGB(235,75,90), Color3.fromRGB(255,185,190), Color3.fromRGB(75,30,40), Color3.fromRGB(45,18,25)) end)
    addButton(themes, "Зелёная", Color3.fromRGB(65,190,130), function() applyTheme(Color3.fromRGB(65,190,130), Color3.fromRGB(175,245,210), Color3.fromRGB(25,60,48), Color3.fromRGB(15,38,30)) end)
    addLabel(themes, "Цветовая тема меняет акцент интерфейса и FOV-круга. Часть уже созданных декоративных элементов может сохранить исходный оттенок.")

    local secScript = addSection(col, "Управление")
    addLabel(secScript, "RightControl или кнопка M скрывает меню.")
    addButton(secScript, "Unload", Color3.fromRGB(150, 45, 60), Unload)
end

-- Скрыть/показать меню: RightControl или кнопка M (для телефона)
local toggleBtn = new("TextButton", {
    Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(10, 120),
    BackgroundColor3 = ACCENT, BorderSizePixel = 0, Text = "M",
    TextColor3 = WHITE, TextSize = 16, Font = Enum.Font.GothamBold,
}, gui)
corner(toggleBtn, 20)
bind(toggleBtn.MouseButton1Click, function() main.Visible = not main.Visible end)
bind(UIS.InputBegan, function(i, gp)
    if not gp and i.KeyCode == Enum.KeyCode.RightControl then main.Visible = not main.Visible end
end)

switchTab("Game")
print("[MM2Hub] ready, RightControl or the M button toggles the menu")
