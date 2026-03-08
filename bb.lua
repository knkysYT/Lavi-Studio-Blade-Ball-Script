local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Player = Players.LocalPlayer
local CoreGui = game:GetService("CoreGui")
for _, g in pairs(CoreGui:GetChildren()) do
    if g.Name == "LaviStudioGUI" then g:Destroy() end
end
local SmartParry = false
local AntiCurve = true
local BallESP = true
local SemiImmortal = false
local MacroHolding = false
local MacroActive = false
local MacroCPS = 150
local IsParried = false
local ParryCount = 0
local ClashSpamming = false
local PosHistory = {}
local CurveAngle = 0
local IsCurving = false
local CachedBall = nil
local CurveFrame = 0
local Connection = nil
local MainConnection = nil
local BallConnection = nil
local function GetBall()
    local balls = workspace:FindFirstChild("Balls")
    if not balls then return nil end
    for _, b in ipairs(balls:GetChildren()) do
        if b:GetAttribute("realBall") then return b end
    end
end
local function GetCachedBall()
    if CachedBall and CachedBall.Parent then return CachedBall end
    CachedBall = GetBall()
    return CachedBall
end
local function GetBallSpeed(Ball)
    local spd = 0
    pcall(function() spd = Ball.zoomies.VectorVelocity.Magnitude end)
    if spd == 0 then pcall(function() spd = Ball.Velocity.Magnitude end) end
    return spd
end
local function GetBallTarget(Ball)
    return Ball:GetAttribute("target")
end
local function IsTargetMe(Ball)
    return GetBallTarget(Ball) == Player.Name
end
local function GetHRP()
    local c = Player.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function GetDistance(Ball)
    local hrp = GetHRP()
    if not hrp then return 9999 end
    return (hrp.Position - Ball.Position).Magnitude
end
local function UpdateCurve(Ball)
    if not Ball then return end
    table.insert(PosHistory, Ball.Position)
    if #PosHistory > 10 then table.remove(PosHistory, 1) end
    if #PosHistory < 3 then IsCurving = false CurveAngle = 0 return end
    local p1 = PosHistory[#PosHistory - 2]
    local p2 = PosHistory[#PosHistory - 1]
    local p3 = PosHistory[#PosHistory]
    local d1 = p2 - p1
    local d2 = p3 - p2
    if d1.Magnitude < 0.1 or d2.Magnitude < 0.1 then IsCurving = false CurveAngle = 0 return end
    local dot = math.clamp(d1.Unit:Dot(d2.Unit), -1, 1)
    CurveAngle = math.deg(math.acos(dot))
    IsCurving = CurveAngle > 10
end
local function Parry()
    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
    task.defer(function()
        task.wait(0.03)
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    end)
end
local function GetThreshold(Ball)
    local speed = GetBallSpeed(Ball)
    local dist = GetDistance(Ball)
    if AntiCurve and IsCurving then
        if CurveAngle > 40 then return 0.18
        elseif CurveAngle > 25 then return 0.25
        else return 0.32 end
    end
    if dist < 6 then return 0.9 end
    if dist < 12 then return 0.72 end
    if speed > 350 then return 0.44
    elseif speed > 250 then return 0.50
    elseif speed > 150 then return 0.55
    elseif speed > 80 then return 0.60 end
    return 0.65
end
local function IsBallApproaching(Ball)
    local hrp = GetHRP()
    if not hrp then return false end
    local ballVel = Vector3.new(0,0,0)
    pcall(function() ballVel = Ball.zoomies.VectorVelocity end)
    if ballVel.Magnitude < 1 then return false end
    local dot = ballVel.Unit:Dot((hrp.Position - Ball.Position).Unit)
    return dot > 0.15
end
local function DoClashSpam()
    if ClashSpamming then return end
    ClashSpamming = true
    task.spawn(function()
        while ClashSpamming do
            Parry()
            task.wait(0.016)
        end
    end)
end
local function StopClashSpam()
    ClashSpamming = false
end
local function StartMacro()
    if MacroActive then return end
    MacroActive = true
    task.spawn(function()
        while MacroHolding and MacroActive do
            VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
            task.wait(0.003)
            VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
            task.wait(1 / MacroCPS)
        end
        MacroActive = false
    end)
end
local function StopMacro()
    MacroHolding = false
    MacroActive = false
end
local siRespawning = false
task.spawn(function()
    while true do
        task.wait(0.25)
        if not SemiImmortal then siRespawning = false continue end
        local char = Player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local dead = not char or not hum or hum.Health <= 0
        if dead and not siRespawning then
            siRespawning = true
            task.spawn(function()
                task.wait(0.3)
                pcall(function() Player:LoadCharacter() end)
                task.wait(4)
                siRespawning = false
            end)
        end
    end
end)
local ESPHighlight, ESPBillboard, ESPDistLabel = nil, nil, nil
local ESPBeamPart, ESPBeam, ESPAttach0, ESPAttach1, ESPConn = nil, nil, nil, nil, nil
local function CleanESP()
    pcall(function() if ESPHighlight then ESPHighlight:Destroy() end end)
    pcall(function() if ESPBillboard then ESPBillboard:Destroy() end end)
    pcall(function() if ESPBeamPart then ESPBeamPart:Destroy() end end)
    pcall(function() if ESPAttach0 then ESPAttach0:Destroy() end end)
    pcall(function() if ESPConn then ESPConn:Disconnect() end end)
    ESPHighlight=nil ESPBillboard=nil ESPDistLabel=nil
    ESPBeamPart=nil ESPBeam=nil ESPAttach0=nil ESPAttach1=nil ESPConn=nil
end
local function StartESP()
    CleanESP()
    ESPConn = RunService.RenderStepped:Connect(function()
        if not BallESP then if ESPHighlight then CleanESP() end return end
        local Ball = GetBall()
        if not Ball then if ESPHighlight then CleanESP() end return end
        local HRP = GetHRP()
        local isTarget = IsTargetMe(Ball)
        local col = isTarget and Color3.fromRGB(255,50,50) or Color3.fromRGB(0,255,70)
        if not ESPHighlight or ESPHighlight.Parent ~= Ball then
            pcall(function() if ESPHighlight then ESPHighlight:Destroy() end end)
            ESPHighlight = Instance.new("Highlight")
            ESPHighlight.Adornee = Ball
            ESPHighlight.FillTransparency = 0.3
            ESPHighlight.OutlineTransparency = 0
            ESPHighlight.Parent = Ball
        end
        ESPHighlight.FillColor = col
        ESPHighlight.OutlineColor = col
        if not ESPBillboard or ESPBillboard.Parent ~= Ball then
            pcall(function() if ESPBillboard then ESPBillboard:Destroy() end end)
            ESPBillboard = Instance.new("BillboardGui")
            ESPBillboard.Adornee = Ball
            ESPBillboard.Size = UDim2.new(0,110,0,26)
            ESPBillboard.StudsOffset = Vector3.new(0,3,0)
            ESPBillboard.AlwaysOnTop = true
            ESPBillboard.Parent = Ball
            ESPDistLabel = Instance.new("TextLabel")
            ESPDistLabel.Size = UDim2.new(1,0,1,0)
            ESPDistLabel.BackgroundColor3 = Color3.fromRGB(0,0,0)
            ESPDistLabel.BackgroundTransparency = 0.45
            ESPDistLabel.Font = Enum.Font.GothamBold
            ESPDistLabel.TextSize = 12
            ESPDistLabel.Text = ""
            ESPDistLabel.Parent = ESPBillboard
            Instance.new("UICorner", ESPDistLabel).CornerRadius = UDim.new(0,5)
        end
        if HRP and ESPDistLabel then
            ESPDistLabel.Text = string.format("%.0fs  %.0fspd", GetDistance(Ball), GetBallSpeed(Ball))
            ESPDistLabel.TextColor3 = col
        end
        if HRP then
            if not ESPBeamPart or ESPBeamPart.Parent ~= workspace then
                pcall(function() if ESPBeamPart then ESPBeamPart:Destroy() end end)
                pcall(function() if ESPAttach0 then ESPAttach0:Destroy() end end)
                ESPBeamPart = Instance.new("Part")
                ESPBeamPart.Anchored = true ESPBeamPart.CanCollide = false
                ESPBeamPart.Transparency = 1 ESPBeamPart.Size = Vector3.new(0.1,0.1,0.1)
                ESPBeamPart.Parent = workspace
                ESPAttach0 = Instance.new("Attachment") ESPAttach0.Parent = HRP
                ESPAttach1 = Instance.new("Attachment") ESPAttach1.Parent = ESPBeamPart
                ESPBeam = Instance.new("Beam")
                ESPBeam.Attachment0 = ESPAttach0 ESPBeam.Attachment1 = ESPAttach1
                ESPBeam.Width0 = 0.12 ESPBeam.Width1 = 0.12
                ESPBeam.FaceCamera = true
                ESPBeam.Transparency = NumberSequence.new(0.45)
                ESPBeam.Parent = ESPBeamPart
            end
            ESPBeamPart.Position = Ball.Position
            ESPBeam.Color = ColorSequence.new(col)
            if ESPAttach0.Parent ~= HRP then
                pcall(function() ESPAttach0:Destroy() end)
                ESPAttach0 = Instance.new("Attachment") ESPAttach0.Parent = HRP
                ESPBeam.Attachment0 = ESPAttach0
            end
        end
    end)
end
local function StartEngine()
    if BallConnection then pcall(function() BallConnection:Disconnect() end) end
    if MainConnection then pcall(function() MainConnection:Disconnect() end) end
    if Connection then pcall(function() Connection:Disconnect() end) end
    IsParried = false CachedBall = nil
    local function ConnectBall(Ball)
        if Connection then Connection:Disconnect() Connection = nil end
        CachedBall = Ball
        Connection = Ball:GetAttributeChangedSignal("target"):Connect(function()
            IsParried = false PosHistory = {} IsCurving = false CurveAngle = 0
            if ClashSpamming then StopClashSpam() end
        end)
    end
    BallConnection = workspace.Balls.ChildAdded:Connect(function()
        task.wait(0.05)
        local Ball = GetBall()
        if Ball then ConnectBall(Ball) end
    end)
    local existing = GetBall()
    if existing then ConnectBall(existing) end
    MainConnection = RunService.PreSimulation:Connect(function()
        if not SmartParry then return end
        local Ball = GetCachedBall()
        if not Ball then return end
        local HRP = GetHRP()
        if not HRP then return end
        CurveFrame = CurveFrame + 1
        if CurveFrame >= 3 then CurveFrame = 0 UpdateCurve(Ball) end
        if not IsTargetMe(Ball) then
            if ClashSpamming then StopClashSpam() end
            return
        end
        local dist = GetDistance(Ball)
        local speed = GetBallSpeed(Ball)
        local frozen = speed < 5
        if frozen then
            IsParried = false
            if ClashSpamming then StopClashSpam() end
            return
        end
        if dist <= 5 then
            if not ClashSpamming then DoClashSpam() end
            if not IsParried then
                Parry()
                IsParried = true
                ParryCount = ParryCount + 1
                task.delay(0.10, function() IsParried = false end)
            end
        elseif dist <= 12 then
            if not ClashSpamming then DoClashSpam() end
            if not IsParried and IsBallApproaching(Ball) then
                if dist / speed <= GetThreshold(Ball) then
                    Parry()
                    IsParried = true
                    ParryCount = ParryCount + 1
                    task.delay(0.18, function() IsParried = false end)
                end
            end
        else
            if ClashSpamming then StopClashSpam() end
            if not IsParried and IsBallApproaching(Ball) and dist / speed <= GetThreshold(Ball) then
                Parry()
                IsParried = true
                ParryCount = ParryCount + 1
                task.delay(0.30, function() IsParried = false end)
            end
        end
    end)
end
local function StopEngine()
    if BallConnection then pcall(function() BallConnection:Disconnect() end) end
    if MainConnection then pcall(function() MainConnection:Disconnect() end) end
    if Connection then pcall(function() Connection:Disconnect() end) end
    BallConnection=nil MainConnection=nil Connection=nil
    IsParried = false
    if ClashSpamming then StopClashSpam() end
end
local C3 = Color3.fromRGB
local GREEN = C3(0, 220, 80)
local DARK = C3(10, 10, 10)
local ROW = C3(20, 20, 20)
local ACCENT = C3(0, 180, 60)
local Gui = Instance.new("ScreenGui")
Gui.Name = "LaviStudioGUI"
Gui.ResetOnSpawn = false
Gui.Parent = CoreGui
local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 520, 0, 310)
Main.Position = UDim2.new(0.5, -260, 0.5, -155)
Main.BackgroundColor3 = DARK
Main.BorderSizePixel = 0
Main.ClipsDescendants = true
Main.Parent = Gui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 12)
local ms = Instance.new("UIStroke", Main)
ms.Color = C3(0,140,50) ms.Thickness = 1.5 ms.Transparency = 0.25
local Hdr = Instance.new("Frame")
Hdr.Size = UDim2.new(1,0,0,36)
Hdr.BackgroundColor3 = C3(13,13,13)
Hdr.BorderSizePixel = 0
Hdr.Parent = Main
Instance.new("UICorner", Hdr).CornerRadius = UDim.new(0,12)
local hfix = Instance.new("Frame")
hfix.Size = UDim2.new(1,0,0,10)
hfix.Position = UDim2.new(0,0,1,-10)
hfix.BackgroundColor3 = C3(13,13,13)
hfix.BorderSizePixel = 0
hfix.Parent = Hdr
local Dot = Instance.new("Frame")
Dot.Size = UDim2.new(0,7,0,7)
Dot.Position = UDim2.new(0,13,0.5,-3)
Dot.BackgroundColor3 = GREEN
Dot.BorderSizePixel = 0
Dot.Parent = Hdr
Instance.new("UICorner", Dot).CornerRadius = UDim.new(1,0)
local function Lbl(parent, txt, x, w, size, color, font, align)
    local l = Instance.new("TextLabel")
    l.Position = UDim2.new(0,x,0,0)
    l.Size = UDim2.new(0,w,1,0)
    l.BackgroundTransparency = 1
    l.Text = txt
    l.TextColor3 = color or C3(255,255,255)
    l.Font = font or Enum.Font.GothamBold
    l.TextSize = size or 13
    l.TextXAlignment = align or Enum.TextXAlignment.Left
    l.Parent = parent
    return l
end
Lbl(Hdr, "LAVI STUDIO", 28, 120, 13, C3(255,255,255))
Lbl(Hdr, "Blade Ball", 142, 80, 11, ACCENT, Enum.Font.Gotham)
local function MkHdrBtn(txt, xOffset, bg)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0,22,0,22)
    b.Position = UDim2.new(1,xOffset,0.5,-11)
    b.BackgroundColor3 = bg or C3(45,45,45)
    b.Text = txt
    b.TextColor3 = C3(190,190,190)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 13
    b.AutoButtonColor = false
    b.BorderSizePixel = 0
    b.Parent = Hdr
    Instance.new("UICorner", b).CornerRadius = UDim.new(0,6)
    return b
end
local MinB = MkHdrBtn("-", -52)
local ClsB = MkHdrBtn("x", -27, C3(55,25,25))
local Sidebar = Instance.new("Frame")
Sidebar.Size = UDim2.new(0,108,1,-36)
Sidebar.Position = UDim2.new(0,0,0,36)
Sidebar.BackgroundColor3 = C3(11,11,11)
Sidebar.BorderSizePixel = 0
Sidebar.Parent = Main
local SideList = Instance.new("UIListLayout")
SideList.Padding = UDim.new(0,3)
SideList.HorizontalAlignment = Enum.HorizontalAlignment.Center
SideList.Parent = Sidebar
local SidePad = Instance.new("UIPadding")
SidePad.PaddingTop = UDim.new(0,8)
SidePad.PaddingLeft = UDim.new(0,5)
SidePad.PaddingRight = UDim.new(0,5)
SidePad.Parent = Sidebar
Instance.new("Frame", Main).Size = UDim2.new(0,1,1,-36)
local sep = Main:FindFirstChildOfClass("Frame")
if sep and sep ~= Hdr then
    sep.Position = UDim2.new(0,108,0,36)
    sep.BackgroundColor3 = C3(28,28,28)
    sep.BorderSizePixel = 0
end
local Content = Instance.new("Frame")
Content.Size = UDim2.new(1,-112,1,-36)
Content.Position = UDim2.new(0,111,0,36)
Content.BackgroundTransparency = 1
Content.Parent = Main
local Pages = {}
local TabBtns = {}
local function MkPage()
    local sc = Instance.new("ScrollingFrame")
    sc.Size = UDim2.new(1,0,1,0)
    sc.BackgroundTransparency = 1
    sc.ScrollBarThickness = 2
    sc.ScrollBarImageColor3 = ACCENT
    sc.CanvasSize = UDim2.new(0,0,0,0)
    sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sc.BorderSizePixel = 0
    sc.Visible = false
    sc.Parent = Content
    local lay = Instance.new("UIListLayout")
    lay.Padding = UDim.new(0,3)
    lay.Parent = sc
    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0,7)
    pad.PaddingRight = UDim.new(0,7)
    pad.Parent = sc
    return sc
end
local function ShowTab(name)
    for n, pg in pairs(Pages) do pg.Visible = (n == name) end
    for n, btn in pairs(TabBtns) do
        if n == name then
            btn.BackgroundColor3 = C3(22,22,22)
            btn.TextColor3 = GREEN
        else
            btn.BackgroundColor3 = C3(11,11,11)
            btn.TextColor3 = C3(110,110,110)
        end
    end
end
local function MkTab(name, icon)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1,0,0,36)
    btn.BackgroundColor3 = C3(11,11,11)
    btn.BorderSizePixel = 0
    btn.Text = icon .. "  " .. name
    btn.TextColor3 = C3(110,110,110)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 11
    btn.AutoButtonColor = false
    btn.Parent = Sidebar
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0,7)
    local pg = MkPage()
    Pages[name] = pg
    TabBtns[name] = btn
    btn.MouseButton1Click:Connect(function() ShowTab(name) end)
    return pg
end
local function MkSection(page, txt)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1,0,0,20)
    f.BackgroundColor3 = C3(17,17,17)
    f.BorderSizePixel = 0
    f.Parent = page
    Instance.new("UICorner", f).CornerRadius = UDim.new(0,5)
    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(0,3,0,10)
    bar.Position = UDim2.new(0,6,0.5,-5)
    bar.BackgroundColor3 = ACCENT
    bar.BorderSizePixel = 0
    bar.Parent = f
    Instance.new("UICorner", bar).CornerRadius = UDim.new(0,2)
    local l = Instance.new("TextLabel")
    l.Text = txt:upper()
    l.Font = Enum.Font.GothamBold
    l.TextSize = 10
    l.TextColor3 = C3(130,130,130)
    l.BackgroundTransparency = 1
    l.Size = UDim2.new(1,-16,1,0)
    l.Position = UDim2.new(0,16,0,0)
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = f
end
local function MkToggle(page, name, default, cb)
    local state = default
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1,0,0,30)
    f.BackgroundColor3 = ROW
    f.BorderSizePixel = 0
    f.Parent = page
    Instance.new("UICorner", f).CornerRadius = UDim.new(0,6)
    local lbl = Instance.new("TextLabel")
    lbl.Text = "  " .. name
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 12
    lbl.TextColor3 = state and C3(230,230,230) or C3(150,150,150)
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim2.new(1,-56,1,0)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = f
    local bg = Instance.new("TextButton")
    bg.Size = UDim2.new(0,38,0,18)
    bg.Position = UDim2.new(1,-46,0.5,-9)
    bg.BackgroundColor3 = state and C3(0,100,0) or C3(38,38,38)
    bg.BorderSizePixel = 0
    bg.Text = ""
    bg.AutoButtonColor = false
    bg.Parent = f
    Instance.new("UICorner", bg).CornerRadius = UDim.new(1,0)
    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0,13,0,13)
    knob.Position = state and UDim2.new(1,-15,0.5,-6) or UDim2.new(0,2,0.5,-6)
    knob.BackgroundColor3 = state and GREEN or C3(90,90,90)
    knob.BorderSizePixel = 0
    knob.Parent = bg
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1,0)
    local function Upd(v)
        bg.BackgroundColor3 = v and C3(0,100,0) or C3(38,38,38)
        knob.BackgroundColor3 = v and GREEN or C3(90,90,90)
        lbl.TextColor3 = v and C3(230,230,230) or C3(150,150,150)
        TweenService:Create(knob, TweenInfo.new(0.1), {Position = v and UDim2.new(1,-15,0.5,-6) or UDim2.new(0,2,0.5,-6)}):Play()
    end
    bg.MouseButton1Click:Connect(function()
        state = not state
        Upd(state)
        cb(state)
    end)
    return {Update = function(v) state = v Upd(v) end}
end
local function MkHint(page, txt)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1,0,0,20)
    f.BackgroundColor3 = C3(13,13,13)
    f.BorderSizePixel = 0
    f.Parent = page
    Instance.new("UICorner", f).CornerRadius = UDim.new(0,5)
    local l = Instance.new("TextLabel")
    l.Text = "  " .. txt
    l.Font = Enum.Font.Gotham
    l.TextSize = 10
    l.TextColor3 = C3(65,65,65)
    l.BackgroundTransparency = 1
    l.Size = UDim2.new(1,0,1,0)
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = f
end
local parryPage = MkTab("Parry", "*")
local survPage  = MkTab("Survival", "+")
local visPage   = MkTab("Visuals", "o")
local statPage  = MkTab("Status", "#")
MkSection(parryPage, "Smart Parry")
local tSP = MkToggle(parryPage, "Smart Parry  [F5]", SmartParry, function(v)
    SmartParry = v
    if v then StartEngine() else StopEngine() end
end)
MkHint(parryPage, "< 5s  panic mode  |  5-12s  clash+parry  |  12s+  threshold")
MkSection(parryPage, "Anti-Curve")
local tAC = MkToggle(parryPage, "Anti-Curve  [F6]", AntiCurve, function(v) AntiCurve = v end)
MkHint(parryPage, "Auto-lowers threshold when curve is detected")
MkSection(parryPage, "Hold Macro")
MkHint(parryPage, "Hold  E  ->  150 CPS spam click")
MkSection(survPage, "Semi Immortal")
local tSI = MkToggle(survPage, "Semi Immortal", SemiImmortal, function(v) SemiImmortal = v end)
MkHint(survPage, "Auto respawns when you die")
MkSection(visPage, "Ball ESP")
local tESP = MkToggle(visPage, "Ball ESP  [F8]", BallESP, function(v)
    BallESP = v
    if not v then CleanESP() end
end)
MkHint(visPage, "Red = target is you  |  Green = others")
local SF = Instance.new("Frame")
SF.Size = UDim2.new(1,0,0,186)
SF.BackgroundColor3 = C3(13,13,13)
SF.BorderSizePixel = 0
SF.Parent = statPage
Instance.new("UICorner", SF).CornerRadius = UDim.new(0,8)
local function MkSL(y, col)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1,-14,0,16)
    l.Position = UDim2.new(0,7,0,y)
    l.BackgroundTransparency = 1
    l.Text = ""
    l.TextColor3 = col or C3(90,90,90)
    l.Font = Enum.Font.Gotham
    l.TextSize = 11
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = SF
    return l
end
local L1 = MkSL(8)
local L2 = MkSL(30, C3(70,70,70))
local L3 = MkSL(52, C3(55,55,55))
local L4 = MkSL(74, C3(48,48,48))
local L5 = MkSL(96, C3(42,42,42))
ShowTab("Parry")
StartESP()
local drag, dragInput, mPos, fPos = false, nil, nil, nil
Hdr.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        drag = true mPos = i.Position fPos = Main.Position
        i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then drag = false end end)
    end
end)
Hdr.InputChanged:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
        dragInput = i
    end
end)
UserInputService.InputChanged:Connect(function(i)
    if i == dragInput and drag then
        local d = i.Position - mPos
        Main.Position = UDim2.new(fPos.X.Scale, fPos.X.Offset + d.X, fPos.Y.Scale, fPos.Y.Offset + d.Y)
    end
end)
local mini = false
MinB.MouseButton1Click:Connect(function()
    mini = not mini
    Sidebar.Visible = not mini
    Content.Visible = not mini
    Main.Size = mini and UDim2.new(0,520,0,36) or UDim2.new(0,520,0,310)
    MinB.Text = mini and "+" or "-"
end)
ClsB.MouseButton1Click:Connect(function()
    SmartParry = false StopEngine() CleanESP() StopClashSpam()
    Gui:Destroy()
end)
RunService.Heartbeat:Connect(function()
    local Ball = GetCachedBall()
    if not Ball then
        L1.Text = SmartParry and "waiting for ball..." or "smart parry off"
        L1.TextColor3 = SmartParry and C3(160,130,20) or C3(70,70,70)
        L2.Text = "" L3.Text = "" L4.Text = "" L5.Text = ""
        return
    end
    local spd = GetBallSpeed(Ball)
    local d = GetDistance(Ball)
    local isMe = IsTargetMe(Ball)
    local mode = d <= 5 and "PANIC" or (d <= 12 and "CLOSE" or "FAR")
    if isMe then
        local tth = spd > 0 and (d/spd) or 0
        local col = mode == "PANIC" and C3(255,60,60) or (mode == "CLOSE" and C3(255,150,0) or C3(255,210,0))
        L1.Text = string.format("TARGET YOU  [%s]  %.1fs  %.0fspd  tth:%.2f", mode, d, spd, tth)
        L1.TextColor3 = col
    else
        L1.Text = string.format("active  spd:%.0f  target: %s", spd, tostring(GetBallTarget(Ball)))
        L1.TextColor3 = C3(0,170,60)
    end
    L2.Text = string.format("parry: %s  count: %d  clash: %s", IsParried and "CD" or "OK", ParryCount, ClashSpamming and "SPAM" or "off")
    if AntiCurve and IsCurving then
        L3.Text = string.format("CURVE!  angle: %.1f  threshold: %.2f", CurveAngle, GetThreshold(Ball))
        L3.TextColor3 = C3(210,70,20)
    else
        L3.Text = string.format("curve: %.1f  threshold: %.2f", CurveAngle, GetThreshold(Ball))
        L3.TextColor3 = C3(50,50,50)
    end
    L4.Text = string.format("semi immortal: %s  macro: %s", SemiImmortal and "ON" or "off", MacroActive and "ACTIVE" or "off")
    L5.Text = string.format("esp: %s  anti-curve: %s  parry: %s", BallESP and "ON" or "off", AntiCurve and "ON" or "off", SmartParry and "ON" or "off")
end)
UserInputService.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.E then
        MacroHolding = true StartMacro()
    elseif i.KeyCode == Enum.KeyCode.F5 then
        SmartParry = not SmartParry tSP.Update(SmartParry)
        if SmartParry then StartEngine() else StopEngine() end
    elseif i.KeyCode == Enum.KeyCode.F6 then
        AntiCurve = not AntiCurve tAC.Update(AntiCurve)
    elseif i.KeyCode == Enum.KeyCode.F8 then
        BallESP = not BallESP tESP.Update(BallESP)
        if not BallESP then CleanESP() end
    end
end)
UserInputService.InputEnded:Connect(function(i)
    if i.KeyCode == Enum.KeyCode.E then StopMacro() end
end)
