local players = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")
local tweenService = game:GetService("TweenService")
local lighting = game:GetService("Lighting")
local runService = game:GetService("RunService")
local httpService = game:GetService("HttpService")

local virtualInputManager = nil
pcall(function()
    virtualInputManager = game:GetService("VirtualInputManager")
end)

local localPlayer = players.LocalPlayer
if not localPlayer then
    repeat
        localPlayer = players.LocalPlayer
        task.wait(0.05)
    until localPlayer
end

local function getGuiParent()
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg then
        local testOk = pcall(function()
            local f = Instance.new("Folder")
            f.Parent = cg
            f:Destroy()
        end)
        if testOk then return cg end
    end
    local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
    if pg then return pg end
    return localPlayer:WaitForChild("PlayerGui", 10) or localPlayer
end

local guiParent = getGuiParent()

-- ❄️ WALKER Winter Frost Blue Theme
local WINTER_BG_IMAGE = "rbxassetid://121475224282849"
local CONFIG_FILE = "walker_winter_config.json"
local BANS_FILE = "walker_script_bans.json"
local LAST_CMD_FILE = "walker_last_cmd_id.txt"
local CONTROL_JSON_URL = "https://raw.githubusercontent.com/jfrmr0108-max/walker-winter-hub/refs/heads/main/control.json"
local DEFAULT_TRANSPARENCY = 0.45

local theme = {
    Main      = Color3.fromRGB(7, 22, 42),
    Secondary = Color3.fromRGB(12, 35, 66),
    Accent    = Color3.fromRGB(79, 209, 255),
    Accent2   = Color3.fromRGB(165, 238, 255),
    Glow      = Color3.fromRGB(56, 189, 248),
    Text      = Color3.fromRGB(240, 249, 255),
    Text2     = Color3.fromRGB(155, 205, 235),
    Card      = Color3.fromRGB(10, 30, 58),
    Btn       = Color3.fromRGB(14, 135, 215),
    Success   = Color3.fromRGB(52, 211, 153),
    Warn      = Color3.fromRGB(125, 211, 252),
    Hover     = Color3.fromRGB(186, 230, 253),
    Error     = Color3.fromRGB(244, 63, 94),
    Border    = Color3.fromRGB(56, 165, 235),
    Neon      = Color3.fromRGB(56, 189, 248),
    Search    = Color3.fromRGB(8, 25, 48),
    Purple    = Color3.fromRGB(59, 130, 246),
}

local function corner(parent, radius)
    local ok, c = pcall(function()
        local inst = Instance.new("UICorner")
        inst.CornerRadius = UDim.new(0, radius or 14)
        inst.Parent = parent
        return inst
    end)
    return ok and c or nil
end

local function stroke(parent, color, thickness, transparency)
    local ok, s = pcall(function()
        local inst = Instance.new("UIStroke")
        inst.Color = color or theme.Border
        inst.Thickness = thickness or 1.5
        inst.Transparency = transparency or 0.2
        inst.Parent = parent
        return inst
    end)
    return ok and s or nil
end

local function gradient(parent, color1, color2, rotation)
    local ok, g = pcall(function()
        local inst = Instance.new("UIGradient")
        inst.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, color1),
            ColorSequenceKeypoint.new(1, color2)
        })
        inst.Rotation = rotation or 45
        inst.Parent = parent
        return inst
    end)
    return ok and g or nil
end

local function createFrameGlow(p1, color)
    local instance = Instance.new("Frame")
    instance.Size = UDim2.new(1, 14, 1, 14)
    instance.Position = UDim2.new(0, -7, 0, -7)
    instance.BackgroundColor3 = color or theme.Neon
    instance.BackgroundTransparency = 0.85
    instance.BorderSizePixel = 0
    instance.ZIndex = 0
    instance.Parent = p1
    corner(instance, 18)
    return instance
end

local function sound(id, vol)
    pcall(function()
        local s = Instance.new("Sound")
        s.SoundId = "rbxassetid://" .. tostring(id)
        s.Volume = vol or 0.25
        s.Parent = game:GetService("SoundService")
        s:Play()
        s.Ended:Once(function() s:Destroy() end)
    end)
end

-- ── CONFIG & REMOTE CONTROL PERSISTENCE ───────────────────────────────────────
local overlayTransparency = DEFAULT_TRANSPARENCY
local savedCopyPlayers = {}
local customTabs = {}
local scriptBannedUsers = {}
local lastExecutedCommandId = 0
local isLocked = false

local function canUseFileSystem()
    return type(writefile) == "function"
        and type(readfile) == "function"
        and type(isfile) == "function"
end

local function safeWrite(file, content)
    if not canUseFileSystem() then return false end
    local ok = pcall(function() writefile(file, tostring(content)) end)
    return ok
end

local function safeRead(file)
    if not canUseFileSystem() then return nil end
    local ok, res = pcall(function()
        if isfile(file) then return readfile(file) end
        return nil
    end)
    return ok and res or nil
end

local function saveConfig()
    pcall(function()
        local savedList = {}
        for name in pairs(savedCopyPlayers) do
            table.insert(savedList, name)
        end
        safeWrite(CONFIG_FILE, httpService:JSONEncode({
            overlayTransparency = overlayTransparency,
            savedCopyPlayers = savedList,
            customTabs = customTabs,
        }))
    end)
end

local function loadConfig()
    local raw = safeRead(CONFIG_FILE)
    if type(raw) ~= "string" or raw == "" then return end
    pcall(function()
        local decoded = httpService:JSONDecode(raw)
        if type(decoded) == "table" then
            if type(decoded.overlayTransparency) == "number" then
                overlayTransparency = math.clamp(decoded.overlayTransparency, 0.1, 0.8)
            end
            if type(decoded.savedCopyPlayers) == "table" then
                savedCopyPlayers = {}
                for _, name in ipairs(decoded.savedCopyPlayers) do
                    if type(name) == "string" and name ~= "" then
                        savedCopyPlayers[name] = true
                    end
                end
            end
            if type(decoded.customTabs) == "table" then
                customTabs = {}
                for _, tab in ipairs(decoded.customTabs) do
                    if type(tab) == "table" and type(tab.name) == "string" and type(tab.commands) == "string" then
                        table.insert(customTabs, { name = tab.name, commands = tab.commands })
                    end
                end
            end
        end
    end)
end

local function loadScriptBans()
    local raw = safeRead(BANS_FILE)
    if type(raw) ~= "string" or raw == "" then return end
    pcall(function()
        local decoded = httpService:JSONDecode(raw)
        if type(decoded) == "table" then
            for _, name in ipairs(decoded) do
                if type(name) == "string" then
                    scriptBannedUsers[string.lower(name)] = true
                end
            end
        end
    end)
end

local function saveScriptBans()
    pcall(function()
        local list = {}
        for userLower, banned in pairs(scriptBannedUsers) do
            if banned then table.insert(list, userLower) end
        end
        safeWrite(BANS_FILE, httpService:JSONEncode(list))
    end)
end

local function loadLastCmdId()
    local raw = safeRead(LAST_CMD_FILE)
    if raw then
        local num = tonumber(raw)
        if num then lastExecutedCommandId = num end
    end
end

local function saveLastCmdId(idNum)
    lastExecutedCommandId = idNum
    safeWrite(LAST_CMD_FILE, tostring(idNum))
end

pcall(loadConfig)
pcall(loadScriptBans)
pcall(loadLastCmdId)

local myNameLower = string.lower(localPlayer.Name)
if scriptBannedUsers[myNameLower] then
    return
end

-- ── MAIN GUI CONTAINER ───────────────────────────────────────────────────────
for _, c in ipairs(guiParent:GetChildren()) do
    if c.Name == "WALKER_WINTER_HUB" or c.Name == "NOX_SYSTEM_HUB" then
        pcall(function() c:Destroy() end)
    end
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "WALKER_WINTER_HUB"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() screenGui.DisplayOrder = 9999 end)
screenGui.Parent = guiParent

local function showNotification(text, color, duration)
    if not screenGui or not screenGui.Parent then return end
    pcall(function()
        local notif = Instance.new("Frame")
        notif.Size = UDim2.new(0, 340, 0, 72)
        notif.Position = UDim2.new(1, 30, 0, 14)
        notif.BackgroundColor3 = theme.Main
        notif.BorderSizePixel = 0
        notif.ZIndex = 200
        notif.ClipsDescendants = true
        notif.Parent = screenGui
        corner(notif, 16)
        stroke(notif, color or theme.Accent, 2, 0.12)

        local title = Instance.new("TextLabel")
        title.BackgroundTransparency = 1
        title.Position = UDim2.new(0, 34, 0, 8)
        title.Size = UDim2.new(0, 170, 0, 16)
        title.Text = "WALKER • WINTER"
        title.TextColor3 = theme.Accent2
        title.Font = Enum.Font.GothamBold
        title.TextSize = 12
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.ZIndex = 203
        title.Parent = notif

        local msg = Instance.new("TextLabel")
        msg.Text = tostring(text)
        msg.Size = UDim2.new(1, -32, 0, 30)
        msg.Position = UDim2.new(0, 22, 0, 26)
        msg.BackgroundTransparency = 1
        msg.TextColor3 = theme.Text
        msg.Font = Enum.Font.Gotham
        msg.TextSize = 13
        msg.TextWrapped = true
        msg.TextXAlignment = Enum.TextXAlignment.Left
        msg.TextYAlignment = Enum.TextYAlignment.Center
        msg.ZIndex = 203
        msg.Parent = notif

        notif:TweenPosition(UDim2.new(1, -350, 0, 14), "Out", "Quad", 0.3, true)
        task.delay(duration or 3, function()
            if notif and notif.Parent then
                pcall(function() notif:TweenPosition(UDim2.new(1, 30, 0, 14), "Out", "Quad", 0.3, true) end)
                task.delay(0.4, function()
                    if notif and notif.Parent then notif:Destroy() end
                end)
            end
        end)
    end)
end

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.new(0, 74, 0, 68)
toggleBtn.Position = UDim2.new(0, 20, 0.5, -34)
toggleBtn.BackgroundColor3 = theme.Secondary
toggleBtn.Text = "WALKER"
toggleBtn.TextColor3 = theme.Text
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 14
toggleBtn.Visible = true
toggleBtn.Active = true
toggleBtn.Draggable = true
toggleBtn.Parent = screenGui
corner(toggleBtn, 20)
stroke(toggleBtn, theme.Accent, 2)
gradient(toggleBtn, Color3.fromRGB(18, 55, 102), Color3.fromRGB(8, 24, 48), 90)
createFrameGlow(toggleBtn, theme.Neon)

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 400, 0, 650)
mainFrame.Position = UDim2.new(0.5, -200, 0.5, -325)
mainFrame.BackgroundColor3 = theme.Main
mainFrame.BackgroundTransparency = 0.08
mainFrame.Visible = false
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.ClipsDescendants = true
mainFrame.Parent = screenGui
corner(mainFrame, 22)
stroke(mainFrame, theme.Accent, 2)
createFrameGlow(mainFrame, theme.Neon)

local function syncToggleLockAppearance()
    if isLocked then
        toggleBtn.Text = "🔒"
        toggleBtn.TextColor3 = theme.Error
    else
        toggleBtn.Text = (mainFrame and mainFrame.Visible) and "✕" or "WALKER"
        toggleBtn.TextColor3 = (mainFrame and mainFrame.Visible) and theme.Error or theme.Text
    end
end

toggleBtn.MouseEnter:Connect(function()
    pcall(function()
        tweenService:Create(toggleBtn, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.new(0, 80, 0, 74) }):Play()
    end)
    if not isLocked then toggleBtn.TextColor3 = theme.Hover end
end)

toggleBtn.MouseLeave:Connect(function()
    pcall(function()
        tweenService:Create(toggleBtn, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(0, 74, 0, 68) }):Play()
    end)
    syncToggleLockAppearance()
end)

local function isTargetMatch(targetListOrSingle)
    if type(targetListOrSingle) == "string" then
        local t = string.lower(targetListOrSingle)
        return t == "all" or t == myNameLower
    elseif type(targetListOrSingle) == "table" then
        for _, entry in ipairs(targetListOrSingle) do
            if type(entry) == "string" then
                local e = string.lower(entry)
                if e == "all" or e == myNameLower then
                    return true
                end
            end
        end
    end
    return false
end

local function terminateHubForUser(reasonText)
    if mainFrame then mainFrame.Visible = false end
    if toggleBtn then toggleBtn.Visible = false end
    showNotification(reasonText or "تم إيقاف السكربت عنك", theme.Error, 4)
    task.delay(1.5, function()
        if screenGui and screenGui.Parent then
            pcall(function() screenGui:Destroy() end)
        end
    end)
end

local function applyControlJson()
    local ok, raw = pcall(function()
        if type(game.HttpGet) == "function" then
            return game:HttpGet(CONTROL_JSON_URL, true)
        elseif type(httpget) == "function" then
            return httpget(CONTROL_JSON_URL)
        end
        return nil
    end)
    if not ok or type(raw) ~= "string" or raw == "" then return end

    local decodeOk, cfg = pcall(function()
        return httpService:JSONDecode(raw)
    end)
    if not decodeOk or type(cfg) ~= "table" then return end

    if type(cfg.ban) == "table" and cfg.ban.enabled == true and isTargetMatch(cfg.ban.targets) then
        scriptBannedUsers[myNameLower] = true
        saveScriptBans()
        terminateHubForUser("⛔ تم حظرك من استخدام السكربت")
        return
    end

    local cmdId = tonumber(cfg.commandId) or 0
    if cmdId > 0 and cmdId <= lastExecutedCommandId then
        return
    end

    if type(cfg.kick) == "table" and cfg.kick.enabled == true and isTargetMatch(cfg.kick.targets) then
        if cmdId > 0 then saveLastCmdId(cmdId) end
        terminateHubForUser("🚫 تم طردك من السكربت")
        return
    end

    if type(cfg.message) == "table" and cfg.message.enabled == true and isTargetMatch(cfg.message.target) then
        if type(cfg.message.text) == "string" and cfg.message.text ~= "" then
            showNotification("📩 " .. cfg.message.text, theme.Accent2, 5)
        end
    end

    if cmdId > 0 then
        saveLastCmdId(cmdId)
    end
end

local uiScale = Instance.new("UIScale")
uiScale.Scale = 1
uiScale.Parent = mainFrame

local function updateResponsiveScale()
    pcall(function()
        local cam = workspace.CurrentCamera
        if not cam then return end
        local vp = cam.ViewportSize
        local scaleW = (vp.X - 24) / 400
        local scaleH = (vp.Y - 24) / 650
        uiScale.Scale = math.clamp(math.min(scaleW, scaleH, 1), 0.62, 1.05)
    end)
end

updateResponsiveScale()
task.spawn(function()
    pcall(function()
        local cam = workspace.CurrentCamera
        if cam then
            cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
        end
        workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
            updateResponsiveScale()
            if workspace.CurrentCamera then
                workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
            end
        end)
    end)
end)

local bgImage = Instance.new("ImageLabel")
bgImage.Name = "WinterFullBackground"
bgImage.Size = UDim2.new(1, 0, 1, 0)
bgImage.Position = UDim2.new(0, 0, 0, 0)
bgImage.BackgroundTransparency = 1
bgImage.Image = WINTER_BG_IMAGE
bgImage.ImageTransparency = 0.15
bgImage.ScaleType = Enum.ScaleType.Crop
bgImage.ZIndex = 1
bgImage.Parent = mainFrame
corner(bgImage, 22)

local winterTint = Instance.new("Frame")
winterTint.Name = "WinterFrostOverlay"
winterTint.Size = UDim2.new(1, 0, 1, 0)
winterTint.Position = UDim2.new(0, 0, 0, 0)
winterTint.BackgroundColor3 = Color3.fromRGB(8, 28, 56)
winterTint.BackgroundTransparency = overlayTransparency
winterTint.BorderSizePixel = 0
winterTint.ZIndex = 2
winterTint.Parent = mainFrame
corner(winterTint, 22)

local function applyBgOpacity()
    winterTint.BackgroundTransparency = math.clamp(overlayTransparency, 0.1, 0.8)
    bgImage.ImageTransparency = math.clamp(0.6 - (overlayTransparency * 0.65), 0.05, 0.5)
end
applyBgOpacity()

local snowLayer = Instance.new("Frame")
snowLayer.Name = "SnowfallLayer"
snowLayer.Size = UDim2.new(1, 0, 1, 0)
snowLayer.BackgroundTransparency = 1
snowLayer.ClipsDescendants = true
snowLayer.ZIndex = 3
snowLayer.Parent = mainFrame

task.spawn(function()
    pcall(function()
        local rng = Random.new()
        for _ = 1, 22 do
            local flake = Instance.new("Frame")
            local sz = rng:NextInteger(3, 6)
            flake.Size = UDim2.new(0, sz, 0, sz)
            flake.Position = UDim2.new(rng:NextNumber(0.02, 0.96), 0, rng:NextNumber(-0.2, 1), 0)
            flake.BackgroundColor3 = theme.Text
            flake.BackgroundTransparency = rng:NextNumber(0.25, 0.65)
            flake.BorderSizePixel = 0
            flake.ZIndex = 3
            flake.Parent = snowLayer
            corner(flake, sz)

            task.spawn(function()
                while screenGui and screenGui.Parent do
                    local okTw = pcall(function()
                        local startX = rng:NextNumber(0.02, 0.95)
                        local driftX = math.clamp(startX + rng:NextNumber(-0.08, 0.08), 0.01, 0.96)
                        local duration = rng:NextNumber(4.5, 9.0)
                        flake.Position = UDim2.new(startX, 0, -0.05, 0)
                        local tw = tweenService:Create(flake, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
                            Position = UDim2.new(driftX, 0, 1.05, 0)
                        })
                        tw:Play()
                        tw.Completed:Wait()
                    end)
                    if not okTw then task.wait(1) end
                end
            end)
            task.wait(0.12)
        end
    end)
end)

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 76)
header.BackgroundColor3 = theme.Secondary
header.BackgroundTransparency = 0.25
header.ZIndex = 5
header.Parent = mainFrame
corner(header, 22)
gradient(header, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 90)

local headerAccentLine = Instance.new("Frame")
headerAccentLine.Size = UDim2.new(1, 0, 0, 2)
headerAccentLine.Position = UDim2.new(0, 0, 1, -2)
headerAccentLine.BackgroundColor3 = theme.Accent
headerAccentLine.BorderSizePixel = 0
headerAccentLine.ZIndex = 6
headerAccentLine.Parent = header
gradient(headerAccentLine, theme.Accent2, theme.Btn, 0)

local headerTitle = Instance.new("TextLabel")
headerTitle.Size = UDim2.new(1, -125, 0, 32)
headerTitle.Position = UDim2.new(0, 18, 0, 12)
headerTitle.Text = "❄️ WALKER WINTER HUB"
headerTitle.TextColor3 = theme.Text
headerTitle.Font = Enum.Font.GothamBold
headerTitle.TextSize = 18
headerTitle.TextXAlignment = Enum.TextXAlignment.Left
headerTitle.BackgroundTransparency = 1
headerTitle.ZIndex = 6
headerTitle.Parent = header

local headerSub = Instance.new("TextLabel")
headerSub.Size = UDim2.new(1, -125, 0, 18)
headerSub.Position = UDim2.new(0, 18, 0, 44)
headerSub.Text = "By Walker (@jafr_cr7) • Winter Frost Edition"
headerSub.TextColor3 = theme.Accent2
headerSub.Font = Enum.Font.GothamBold
headerSub.TextSize = 10
headerSub.TextXAlignment = Enum.TextXAlignment.Left
headerSub.BackgroundTransparency = 1
headerSub.ZIndex = 6
headerSub.Parent = header

local bgPlusBtn = Instance.new("TextButton")
bgPlusBtn.Size = UDim2.new(0, 24, 0, 24)
bgPlusBtn.Position = UDim2.new(1, -104, 0.5, -12)
bgPlusBtn.BackgroundColor3 = Color3.fromRGB(14, 45, 86)
bgPlusBtn.Text = "+"
bgPlusBtn.TextColor3 = theme.Accent2
bgPlusBtn.Font = Enum.Font.GothamBold
bgPlusBtn.TextSize = 14
bgPlusBtn.ZIndex = 6
bgPlusBtn.Parent = header
corner(bgPlusBtn, 7)
stroke(bgPlusBtn, theme.Border, 1)

local bgMinusBtn = Instance.new("TextButton")
bgMinusBtn.Size = UDim2.new(0, 24, 0, 24)
bgMinusBtn.Position = UDim2.new(1, -75, 0.5, -12)
bgMinusBtn.BackgroundColor3 = Color3.fromRGB(14, 45, 86)
bgMinusBtn.Text = "-"
bgMinusBtn.TextColor3 = theme.Accent2
bgMinusBtn.Font = Enum.Font.GothamBold
bgMinusBtn.TextSize = 14
bgMinusBtn.ZIndex = 6
bgMinusBtn.Parent = header
corner(bgMinusBtn, 7)
stroke(bgMinusBtn, theme.Border, 1)

bgPlusBtn.MouseButton1Click:Connect(function()
    overlayTransparency = math.max(0.1, overlayTransparency - 0.1)
    applyBgOpacity()
    saveConfig()
    showNotification("وضوح الصورة الشتوية: " .. math.floor((1 - overlayTransparency) * 100) .. "%", theme.Accent, 1.5)
end)

bgMinusBtn.MouseButton1Click:Connect(function()
    overlayTransparency = math.min(0.8, overlayTransparency + 0.1)
    applyBgOpacity()
    saveConfig()
    showNotification("تغميق الخلفية لوضوح النص: " .. math.floor(overlayTransparency * 100) .. "%", theme.Accent, 1.5)
end)

local closeMainBtn = Instance.new("TextButton")
closeMainBtn.Size = UDim2.new(0, 34, 0, 34)
closeMainBtn.Position = UDim2.new(1, -44, 0.5, -17)
closeMainBtn.BackgroundColor3 = Color3.fromRGB(14, 38, 74)
closeMainBtn.Text = "✕"
closeMainBtn.TextColor3 = theme.Text2
closeMainBtn.Font = Enum.Font.GothamBold
closeMainBtn.TextSize = 14
closeMainBtn.ZIndex = 6
closeMainBtn.Parent = header
corner(closeMainBtn, 10)
stroke(closeMainBtn, theme.Border, 1)

closeMainBtn.MouseButton1Click:Connect(function()
    if isLocked then
        showNotification("الواجهة مقفلة! افتح القفل من تبويب AFK", theme.Warn, 2)
        return
    end
    sound(12221967, 0.2)
    mainFrame.Visible = false
    syncToggleLockAppearance()
end)

local tabbar = Instance.new("Frame")
tabbar.Size = UDim2.new(1, -28, 0, 46)
tabbar.Position = UDim2.new(0, 14, 0, 88)
tabbar.BackgroundColor3 = theme.Search
tabbar.BackgroundTransparency = 0.25
tabbar.ZIndex = 5
tabbar.Parent = mainFrame
corner(tabbar, 12)
stroke(tabbar, theme.Border, 1.2)

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabLayout.Padding = UDim.new(0, 3)
tabLayout.Parent = tabbar

local pagesContainer = Instance.new("Frame")
pagesContainer.Size = UDim2.new(1, -28, 1, -146)
pagesContainer.Position = UDim2.new(0, 14, 0, 142)
pagesContainer.BackgroundTransparency = 1
pagesContainer.ZIndex = 5
pagesContainer.Parent = mainFrame

local protPage = Instance.new("ScrollingFrame")
protPage.Size = UDim2.new(1, 0, 1, 0)
protPage.BackgroundTransparency = 1
protPage.Visible = false
protPage.ScrollBarThickness = 3
protPage.CanvasSize = UDim2.new(0, 0, 0, 520)
protPage.ZIndex = 6
protPage.Parent = pagesContainer

local copyPage = Instance.new("ScrollingFrame")
copyPage.Size = UDim2.new(1, 0, 1, 0)
copyPage.BackgroundTransparency = 1
copyPage.Visible = false
copyPage.ScrollBarThickness = 3
copyPage.CanvasSize = UDim2.new(0, 0, 0, 1130)
copyPage.ZIndex = 6
copyPage.Parent = pagesContainer

local hidePage = Instance.new("Frame")
hidePage.Size = UDim2.new(1, 0, 1, 0)
hidePage.BackgroundTransparency = 1
hidePage.Visible = false
hidePage.ZIndex = 6
hidePage.Parent = pagesContainer

local afkPage = Instance.new("Frame")
afkPage.Size = UDim2.new(1, 0, 1, 0)
afkPage.BackgroundTransparency = 1
afkPage.Visible = false
afkPage.ZIndex = 6
afkPage.Parent = pagesContainer

local dogCharPage = Instance.new("ScrollingFrame")
dogCharPage.Size = UDim2.new(1, 0, 1, 0)
dogCharPage.BackgroundTransparency = 1
dogCharPage.Visible = false
dogCharPage.ScrollBarThickness = 3
dogCharPage.CanvasSize = UDim2.new(0, 0, 0, 320)
dogCharPage.ZIndex = 6
dogCharPage.Parent = pagesContainer

local logPage = Instance.new("Frame")
logPage.Size = UDim2.new(1, 0, 1, 0)
logPage.BackgroundTransparency = 1
logPage.Visible = true
logPage.ZIndex = 6
logPage.Parent = pagesContainer

local function switchTab(page)
    sound(12221967, 0.15)
    protPage.Visible    = (page == protPage)
    copyPage.Visible    = (page == copyPage)
    hidePage.Visible    = (page == hidePage)
    afkPage.Visible     = (page == afkPage)
    dogCharPage.Visible = (page == dogCharPage)
    logPage.Visible     = (page == logPage)
end

local function makeTabBtn(name, targetPage)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0.16, 0, 1, -8)
    btn.Position = UDim2.new(0, 0, 0, 4)
    btn.BackgroundColor3 = theme.Card
    btn.BackgroundTransparency = 0.2
    btn.Text = name
    btn.TextColor3 = theme.Text2
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10
    btn.ZIndex = 6
    btn.Parent = tabbar
    corner(btn, 9)
    stroke(btn, theme.Border, 1)
    btn.MouseButton1Click:Connect(function() switchTab(targetPage) end)
    return btn
end

makeTabBtn("📊 لوق", logPage)
makeTabBtn("🥷 إخفاء", hidePage)
makeTabBtn("📋 نسخ", copyPage)
makeTabBtn("💤 AFK", afkPage)
makeTabBtn("🐕 DOG", dogCharPage)
makeTabBtn("🛡️ حماية", protPage)
switchTab(logPage)

-- ═════════════════════════════════════════════════════════════════════════════
-- TAB 1: LOG / PLAYER TRACKER
-- ═════════════════════════════════════════════════════════════════════════════
local trackedData = {}
local trackerUIElements = {}
local joinLeaveAlertsEnabled = true

local function copyTextToClipboard(txt)
    local ok = false
    pcall(function()
        if type(setclipboard) == "function" then
            setclipboard(txt)
            ok = true
        elseif type(toclipboard) == "function" then
            toclipboard(txt)
            ok = true
        end
    end)
    if ok then
        showNotification("تم نسخ الاسم: " .. txt, theme.Success, 2)
    else
        showNotification("اللاعب: " .. txt, theme.Accent, 2.5)
    end
end

local function initPlayerLog(p)
    local name = p.Name
    if not trackedData[name] then
        trackedData[name] = {
            joins = 0, leaves = 0, totalTime = 0, lastJoin = nil, isOnline = false,
            displayName = p.DisplayName, userId = p.UserId,
        }
    end
    local data = trackedData[name]
    data.joins = data.joins + 1
    data.lastJoin = os.time()
    data.isOnline = true
    data.displayName = p.DisplayName
    data.userId = p.UserId
end

for _, p in pairs(players:GetPlayers()) do pcall(initPlayerLog, p) end

local function findPlayerByName(query)
    if query == "" then return nil end
    local q = string.lower(query)
    for _, p in pairs(players:GetPlayers()) do
        if string.lower(p.DisplayName) == q or string.lower(p.Name) == q then return p end
    end
    for _, p in pairs(players:GetPlayers()) do
        if string.find(string.lower(p.DisplayName), q, 1, true) or string.find(string.lower(p.Name), q, 1, true) then return p end
    end
    return nil
end

local function updateTrackerFrame(name)
    local ui = trackerUIElements[name]
    local data = trackedData[name]
    if not ui or not data then return end
    local isOnline = data.isOnline
    local totalTime = data.totalTime
    if isOnline and data.lastJoin then totalTime = totalTime + (os.time() - data.lastJoin) end
    local h = math.floor(totalTime / 3600)
    local m = math.floor(totalTime % 3600 / 60)
    local s = totalTime % 60
    local timeStr = h > 0 and string.format("الوقت: %02d:%02d:%02d", h, m, s) or string.format("الوقت: %02d:%02d", m, s)
    ui.nameLabel.Text = (data.displayName or name) .. " (@" .. name .. ")"
    ui.statusLabel.Text = isOnline and "متصل" or "غير متصل"
    ui.statusLabel.TextColor3 = isOnline and theme.Success or theme.Error
    ui.statsLabel.Text = "دخول: " .. data.joins .. "  |  خروج: " .. data.leaves
    ui.timeLabel.Text = timeStr
end

players.PlayerAdded:Connect(function(player)
    pcall(initPlayerLog, player)
    if joinLeaveAlertsEnabled then
        showNotification("🟢 دخل السيرفر: " .. (player.DisplayName or player.Name) .. " (@" .. player.Name .. ")", theme.Success, 3)
    end
    if trackerUIElements[player.Name] then updateTrackerFrame(player.Name) end
end)

players.PlayerRemoving:Connect(function(player)
    local name = player.Name
    local data = trackedData[name]
    if data and data.isOnline then
        data.leaves = data.leaves + 1
        if data.lastJoin then data.totalTime = data.totalTime + (os.time() - data.lastJoin) end
        data.isOnline = false
    end
    if joinLeaveAlertsEnabled then
        showNotification("🔴 خرج من السيرفر: @" .. name, theme.Error, 3)
    end
    if trackerUIElements[name] then updateTrackerFrame(name) end
end)

local searchBoxFrame = Instance.new("Frame")
searchBoxFrame.Size = UDim2.new(1, 0, 0, 44)
searchBoxFrame.BackgroundColor3 = theme.Search
searchBoxFrame.BackgroundTransparency = 0.25
searchBoxFrame.ZIndex = 7
searchBoxFrame.Parent = logPage
corner(searchBoxFrame, 12)
stroke(searchBoxFrame, theme.Border, 1.2)

local trackerInput = Instance.new("TextBox")
trackerInput.Size = UDim2.new(1, -144, 1, 0)
trackerInput.Position = UDim2.new(0, 12, 0, 0)
trackerInput.PlaceholderText = "🔍 ابحث عن لاعب لتتبعه..."
trackerInput.PlaceholderColor3 = theme.Text2
trackerInput.Text = ""
trackerInput.TextColor3 = theme.Text
trackerInput.Font = Enum.Font.GothamMedium
trackerInput.TextSize = 12
trackerInput.TextXAlignment = "Left"
trackerInput.BackgroundTransparency = 1
trackerInput.ClearTextOnFocus = false
trackerInput.ZIndex = 8
trackerInput.Parent = searchBoxFrame

local clearTrackerInputBtn = Instance.new("TextButton")
clearTrackerInputBtn.Size = UDim2.new(0, 24, 0, 24)
clearTrackerInputBtn.Position = UDim2.new(1, -135, 0.5, -12)
clearTrackerInputBtn.BackgroundColor3 = Color3.fromRGB(16, 48, 92)
clearTrackerInputBtn.Text = "✕"
clearTrackerInputBtn.TextColor3 = theme.Text2
clearTrackerInputBtn.Font = Enum.Font.GothamBold
clearTrackerInputBtn.TextSize = 11
clearTrackerInputBtn.ZIndex = 8
clearTrackerInputBtn.Parent = searchBoxFrame
corner(clearTrackerInputBtn, 7)

clearTrackerInputBtn.MouseButton1Click:Connect(function()
    trackerInput.Text = ""
end)

local alertToggleBtn = Instance.new("TextButton")
alertToggleBtn.Size = UDim2.new(0, 96, 0, 30)
alertToggleBtn.Position = UDim2.new(1, -104, 0.5, -15)
alertToggleBtn.BackgroundColor3 = theme.Success
alertToggleBtn.Text = "تنبيه: ON"
alertToggleBtn.TextColor3 = Color3.new(1, 1, 1)
alertToggleBtn.Font = Enum.Font.GothamBold
alertToggleBtn.TextSize = 10
alertToggleBtn.ZIndex = 8
alertToggleBtn.Parent = searchBoxFrame
corner(alertToggleBtn, 8)

alertToggleBtn.MouseButton1Click:Connect(function()
    joinLeaveAlertsEnabled = not joinLeaveAlertsEnabled
    alertToggleBtn.BackgroundColor3 = joinLeaveAlertsEnabled and theme.Success or Color3.fromRGB(20, 58, 105)
    alertToggleBtn.Text = joinLeaveAlertsEnabled and "تنبيه: ON" or "تنبيه: OFF"
end)

local trackerScroll = Instance.new("ScrollingFrame")
trackerScroll.Size = UDim2.new(1, 0, 1, -54)
trackerScroll.Position = UDim2.new(0, 0, 0, 54)
trackerScroll.BackgroundTransparency = 1
trackerScroll.ScrollBarThickness = 3
trackerScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
trackerScroll.ZIndex = 7
trackerScroll.Parent = logPage

local trackerListLayout = Instance.new("UIListLayout")
trackerListLayout.Padding = UDim.new(0, 10)
trackerListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
trackerListLayout.Parent = trackerScroll

local function addTrackerPlayer(p)
    local name = p.Name
    if trackerUIElements[name] then return false end
    if not trackedData[name] then initPlayerLog(p) end

    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, -4, 0, 78)
    card.BackgroundColor3 = theme.Card
    card.BackgroundTransparency = 0.25
    card.ZIndex = 8
    card.Parent = trackerScroll
    corner(card, 14)
    stroke(card, theme.Border, 1.2)
    gradient(card, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 45)

    local avImg = Instance.new("ImageLabel")
    avImg.Size = UDim2.new(0, 52, 0, 52)
    avImg.Position = UDim2.new(0, 12, 0.5, -26)
    avImg.BackgroundColor3 = theme.Search
    avImg.ZIndex = 9
    avImg.Parent = card
    corner(avImg, 26)
    task.spawn(function()
        pcall(function()
            avImg.Image = players:GetUserThumbnailAsync(p.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
    end)

    local lblName = Instance.new("TextLabel")
    lblName.Size = UDim2.new(0.58, 0, 0, 18)
    lblName.Position = UDim2.new(0, 74, 0, 10)
    lblName.Text = p.DisplayName .. " (@" .. name .. ")"
    lblName.TextColor3 = theme.Text
    lblName.Font = Enum.Font.GothamBold
    lblName.TextSize = 12
    lblName.TextXAlignment = "Left"
    lblName.BackgroundTransparency = 1
    lblName.ZIndex = 9
    lblName.Parent = card

    local lblStatus = Instance.new("TextLabel")
    lblStatus.Size = UDim2.new(0.58, 0, 0, 14)
    lblStatus.Position = UDim2.new(0, 74, 0, 28)
    lblStatus.Text = "متصل"
    lblStatus.TextColor3 = theme.Success
    lblStatus.Font = Enum.Font.GothamBold
    lblStatus.TextSize = 10
    lblStatus.TextXAlignment = "Left"
    lblStatus.BackgroundTransparency = 1
    lblStatus.ZIndex = 9
    lblStatus.Parent = card

    local lblStats = Instance.new("TextLabel")
    lblStats.Size = UDim2.new(0.58, 0, 0, 14)
    lblStats.Position = UDim2.new(0, 74, 0, 43)
    lblStats.Text = "دخول: 1 | خروج: 0"
    lblStats.TextColor3 = theme.Text2
    lblStats.Font = Enum.Font.Gotham
    lblStats.TextSize = 10
    lblStats.TextXAlignment = "Left"
    lblStats.BackgroundTransparency = 1
    lblStats.ZIndex = 9
    lblStats.Parent = card

    local lblTime = Instance.new("TextLabel")
    lblTime.Size = UDim2.new(0.58, 0, 0, 14)
    lblTime.Position = UDim2.new(0, 74, 0, 58)
    lblTime.Text = "الوقت: 00:00"
    lblTime.TextColor3 = theme.Accent
    lblTime.Font = Enum.Font.GothamBold
    lblTime.TextSize = 10
    lblTime.TextXAlignment = "Left"
    lblTime.BackgroundTransparency = 1
    lblTime.ZIndex = 9
    lblTime.Parent = card

    local copyNameBtn = Instance.new("TextButton")
    copyNameBtn.Size = UDim2.new(0, 44, 0, 28)
    copyNameBtn.Position = UDim2.new(1, -76, 0.5, -14)
    copyNameBtn.Text = "نسخ"
    copyNameBtn.TextColor3 = Color3.new(1, 1, 1)
    copyNameBtn.Font = Enum.Font.GothamBold
    copyNameBtn.TextSize = 10
    copyNameBtn.BackgroundColor3 = theme.Btn
    copyNameBtn.ZIndex = 9
    copyNameBtn.Parent = card
    corner(copyNameBtn, 8)
    copyNameBtn.MouseButton1Click:Connect(function() copyTextToClipboard(name) end)

    local removeBtn = Instance.new("TextButton")
    removeBtn.Size = UDim2.new(0, 26, 0, 28)
    removeBtn.Position = UDim2.new(1, -28, 0.5, -14)
    removeBtn.Text = "✕"
    removeBtn.TextColor3 = theme.Text2
    removeBtn.Font = Enum.Font.GothamBold
    removeBtn.TextSize = 12
    removeBtn.BackgroundColor3 = Color3.fromRGB(16, 48, 92)
    removeBtn.ZIndex = 9
    removeBtn.Parent = card
    corner(removeBtn, 8)
    stroke(removeBtn, theme.Border, 1)

    removeBtn.MouseButton1Click:Connect(function()
        card:Destroy()
        trackerUIElements[name] = nil
        trackerScroll.CanvasSize = UDim2.new(0, 0, 0, trackerListLayout.AbsoluteContentSize.Y + 10)
    end)

    trackerUIElements[name] = {
        frame = card, nameLabel = lblName, statusLabel = lblStatus, statsLabel = lblStats, timeLabel = lblTime
    }
    updateTrackerFrame(name)
    trackerScroll.CanvasSize = UDim2.new(0, 0, 0, trackerListLayout.AbsoluteContentSize.Y + 10)
    return true
end

trackerInput.FocusLost:Connect(function(enter)
    if enter and trackerInput.Text ~= "" then
        local p = findPlayerByName(trackerInput.Text)
        if p then
            addTrackerPlayer(p)
            trackerInput.Text = ""
        end
    end
end)

runService.Heartbeat:Connect(function()
    for name in pairs(trackerUIElements) do pcall(updateTrackerFrame, name) end
end)

-- ═════════════════════════════════════════════════════════════════════════════
-- TAB 2: HIDE SYSTEM
-- ═════════════════════════════════════════════════════════════════════════════
local hiddenPlayersMap = {}
local selfHidden = false

local function hideCharParts(char)
    if char and char.Parent then
        for _, descendant in ipairs(char:GetDescendants()) do
            if not descendant:IsA("BasePart") then
                if descendant:IsA("Decal") or descendant:IsA("Texture") then
                    descendant.Transparency = 1
                end
            else
                descendant.Transparency = 1
            end
        end
        task.wait(0.01)
        pcall(function() char:Destroy() end)
    end
end

local hideHeaderFrame = Instance.new("Frame")
hideHeaderFrame.Size = UDim2.new(1, 0, 0, 78)
hideHeaderFrame.Position = UDim2.new(0, 0, 0, 0)
hideHeaderFrame.BackgroundColor3 = theme.Card
hideHeaderFrame.BackgroundTransparency = 0.25
hideHeaderFrame.BorderSizePixel = 0
hideHeaderFrame.ZIndex = 7
hideHeaderFrame.Parent = hidePage
corner(hideHeaderFrame, 12)
stroke(hideHeaderFrame, theme.Border, 1.2)
gradient(hideHeaderFrame, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 90)

local hideCounterLbl = Instance.new("TextLabel")
hideCounterLbl.Size = UDim2.new(1, 0, 0, 28)
hideCounterLbl.Position = UDim2.new(0, 0, 0, 4)
hideCounterLbl.Text = "🔒 Hidden Players: 0"
hideCounterLbl.TextColor3 = theme.Accent
hideCounterLbl.Font = Enum.Font.GothamBold
hideCounterLbl.TextSize = 13
hideCounterLbl.BackgroundTransparency = 1
hideCounterLbl.ZIndex = 8
hideCounterLbl.Parent = hideHeaderFrame

local hideAllBtn = Instance.new("TextButton")
hideAllBtn.Size = UDim2.new(0.46, 0, 0, 30)
hideAllBtn.Position = UDim2.new(0.03, 0, 0, 38)
hideAllBtn.BackgroundColor3 = theme.Btn
hideAllBtn.Text = "إخفاء الكل (Hide All)"
hideAllBtn.TextColor3 = theme.Text
hideAllBtn.Font = Enum.Font.GothamBold
hideAllBtn.TextSize = 10
hideAllBtn.ZIndex = 8
hideAllBtn.Parent = hideHeaderFrame
corner(hideAllBtn, 8)

local showAllBtn = Instance.new("TextButton")
showAllBtn.Size = UDim2.new(0.46, 0, 0, 30)
showAllBtn.Position = UDim2.new(0.51, 0, 0, 38)
showAllBtn.BackgroundColor3 = theme.Success
showAllBtn.Text = "إظهار الكل (Show All)"
showAllBtn.TextColor3 = Color3.new(1, 1, 1)
showAllBtn.Font = Enum.Font.GothamBold
showAllBtn.TextSize = 10
showAllBtn.ZIndex = 8
showAllBtn.Parent = hideHeaderFrame
corner(showAllBtn, 8)

local ScrollingFrameHide = Instance.new("ScrollingFrame")
ScrollingFrameHide.Size = UDim2.new(1, 0, 1, -86)
ScrollingFrameHide.Position = UDim2.new(0, 0, 0, 86)
ScrollingFrameHide.BackgroundTransparency = 1
ScrollingFrameHide.BorderSizePixel = 0
ScrollingFrameHide.ScrollBarThickness = 4
ScrollingFrameHide.ScrollBarImageColor3 = theme.Accent
ScrollingFrameHide.CanvasSize = UDim2.new(0, 0, 0, 0)
ScrollingFrameHide.AutomaticCanvasSize = Enum.AutomaticSize.Y
ScrollingFrameHide.ZIndex = 7
ScrollingFrameHide.Parent = hidePage

local UIListLayoutHide = Instance.new("UIListLayout")
UIListLayoutHide.Padding = UDim.new(0, 10)
UIListLayoutHide.Parent = ScrollingFrameHide

local function setPlayerHiddenState(player, state)
    if state then
        hiddenPlayersMap[player.Name] = true
        if player.Character then hideCharParts(player.Character) end
    else
        hiddenPlayersMap[player.Name] = nil
        if not player.Character or not player.Character.Parent then
            pcall(function() player:LoadCharacter() end)
        end
    end
end

local function updateHideList()
    pcall(function()
        for _, child in ipairs(ScrollingFrameHide:GetChildren()) do
            if child:IsA("Frame") then child:Destroy() end
        end

        for _, player in ipairs(players:GetPlayers()) do
            if player ~= localPlayer then
                local isHidden = hiddenPlayersMap[player.Name]
                local card = Instance.new("Frame")
                card.Size = UDim2.new(1, 0, 0, 60)
                card.BackgroundColor3 = theme.Card
                card.BackgroundTransparency = 0.25
                card.BorderSizePixel = 0
                card.ZIndex = 8
                card.Parent = ScrollingFrameHide
                corner(card, 14)
                stroke(card, isHidden and theme.Success or theme.Border, 1.2)
                gradient(card, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 45)

                local nameLbl = Instance.new("TextLabel")
                nameLbl.Size = UDim2.new(0.55, 0, 1, 0)
                nameLbl.Position = UDim2.new(0, 16, 0, 0)
                nameLbl.Text = player.Name
                nameLbl.TextColor3 = isHidden and theme.Success or theme.Text
                nameLbl.TextSize = 14
                nameLbl.Font = Enum.Font.GothamBold
                nameLbl.TextXAlignment = "Left"
                nameLbl.BackgroundTransparency = 1
                nameLbl.ZIndex = 9
                nameLbl.Parent = card

                local btnAction = Instance.new("TextButton")
                btnAction.Size = UDim2.new(0, 86, 0, 36)
                btnAction.Position = UDim2.new(1, -98, 0, 12)
                btnAction.Text = isHidden and "SHOW" or "HIDE"
                btnAction.TextColor3 = theme.Text
                btnAction.Font = Enum.Font.GothamBold
                btnAction.TextSize = 12
                btnAction.BackgroundColor3 = isHidden and theme.Success or theme.Btn
                btnAction.BorderSizePixel = 0
                btnAction.ZIndex = 9
                btnAction.Parent = card
                corner(btnAction, 10)

                btnAction.MouseButton1Click:Connect(function()
                    setPlayerHiddenState(player, not hiddenPlayersMap[player.Name])
                    updateHideList()
                end)
            end
        end

        local selfCard = Instance.new("Frame")
        selfCard.Size = UDim2.new(1, 0, 0, 64)
        selfCard.BackgroundColor3 = theme.Card
        selfCard.BackgroundTransparency = 0.25
        selfCard.BorderSizePixel = 0
        selfCard.ZIndex = 8
        selfCard.Parent = ScrollingFrameHide
        corner(selfCard, 14)
        stroke(selfCard, theme.Accent2, 1.5)
        gradient(selfCard, Color3.fromRGB(20, 62, 118), Color3.fromRGB(9, 25, 48), 45)

        local selfNameLbl = Instance.new("TextLabel")
        selfNameLbl.Size = UDim2.new(0.5, 0, 1, 0)
        selfNameLbl.Position = UDim2.new(0, 16, 0, 0)
        selfNameLbl.Text = localPlayer.Name .. " (You)"
        selfNameLbl.TextColor3 = theme.Accent2
        selfNameLbl.TextSize = 14
        selfNameLbl.Font = Enum.Font.GothamBold
        selfNameLbl.TextXAlignment = "Left"
        selfNameLbl.BackgroundTransparency = 1
        selfNameLbl.ZIndex = 9
        selfNameLbl.Parent = selfCard

        local selfBtn = Instance.new("TextButton")
        selfBtn.Size = UDim2.new(0, 96, 0, 38)
        selfBtn.Position = UDim2.new(1, -108, 0, 13)
        selfBtn.Text = selfHidden and "UNHIDE" or "HIDE ME"
        selfBtn.TextColor3 = theme.Text
        selfBtn.Font = Enum.Font.GothamBold
        selfBtn.TextSize = 12
        selfBtn.BackgroundColor3 = selfHidden and theme.Success or theme.Btn
        selfBtn.ZIndex = 9
        selfBtn.Parent = selfCard
        corner(selfBtn, 10)

        selfBtn.MouseButton1Click:Connect(function()
            selfHidden = not selfHidden
            if not selfHidden then
                pcall(function() localPlayer:LoadCharacter() end)
            else
                if localPlayer.Character then hideCharParts(localPlayer.Character) end
            end
            updateHideList()
        end)

        local count = 0
        for _ in pairs(hiddenPlayersMap) do count = count + 1 end
        hideCounterLbl.Text = "🔒 Hidden Players: " .. count
    end)
end

hideAllBtn.MouseButton1Click:Connect(function()
    for _, p in ipairs(players:GetPlayers()) do
        if p ~= localPlayer then
            setPlayerHiddenState(p, true)
        end
    end
    updateHideList()
    showNotification("تم إخفاء جميع اللاعبين", theme.Accent, 2)
end)

showAllBtn.MouseButton1Click:Connect(function()
    for name in pairs(hiddenPlayersMap) do
        hiddenPlayersMap[name] = nil
    end
    for _, p in ipairs(players:GetPlayers()) do
        if p ~= localPlayer and (not p.Character or not p.Character.Parent) then
            pcall(function() p:LoadCharacter() end)
        end
    end
    updateHideList()
    showNotification("تم إظهار اللاعبين", theme.Success, 2)
end)

players.PlayerAdded:Connect(function(player)
    player.CharacterAdded:Connect(function(c)
        if hiddenPlayersMap[player.Name] then hideCharParts(c) end
    end)
    updateHideList()
end)

players.PlayerRemoving:Connect(function(player)
    hiddenPlayersMap[player.Name] = nil
    updateHideList()
end)

for _, p in ipairs(players:GetPlayers()) do
    p.CharacterAdded:Connect(function(c)
        if hiddenPlayersMap[p.Name] then hideCharParts(c) end
    end)
end

pcall(updateHideList)

-- ═════════════════════════════════════════════════════════════════════════════
-- TAB 3: COPY SYSTEM
-- ═════════════════════════════════════════════════════════════════════════════
local hiddenMode = false
local secondExecutionMode = false
local infiniteCopy = false
local gamedMode = false
local copySpamAdminActive = false
local copySpamGamedActive = false
local copyFilterQuery = ""

local v3_cmds = {
    [1] = "/kill sa /re sa /res sa /clogs sa /logs sa /nv sa /re sa /res sa /clogs sa /logs sa /nv sa",
    [2] = "/re sa /res sa /clogs sa /logs sa /nv sa /ice sa /kill sa /re sa /res sa /clogs sa /logs sa /nv sa",
    [3] = "!dog sa /char sa miri /ice sa /titlepk sa فحبه",
    [4] = "/re sa /res sa /clogs sa /logs sa /kill sa /nv sa /re sa /res sa /clogs sa /logs sa /kill sa /nv sa",
}

local v4_cmds = {
    [1] = "/explode sa /re sa /res sa /loopkill sa /clogs sa /logs sa /nv sa /loopwarp sa /blur sa",
    [2] = "/explode sa /re sa /res sa /loopkill sa /clogs sa /logs sa /nv sa /loopwarp sa /blur sa /explode sa",
    [3] = "/explode sa /res sa /clogs sa /logs sa /loopkill sa /nv sa /loopwarp sa /blur sa",
}

local function f1_remote()
    local r = replicatedStorage:FindFirstChild("RemoteEvents")
    return r and r:FindFirstChild("DataService") or nil
end

local function f2_remote()
    local h = replicatedStorage:FindFirstChild("HDAdminHDClient")
    local s = h and h:FindFirstChild("Signals")
    return s and s:FindFirstChild("RequestCommandModification") or nil
end

local function f3_remote(cmd)
    if cmd == "" then return false end
    local ds = f1_remote()
    local mod = f2_remote()
    if secondExecutionMode then
        local h = replicatedStorage:FindFirstChild("HDAdminHDClient")
        local s = h and h:FindFirstChild("Signals")
        local req = s and s:FindFirstChild("RequestCommand")
        if req then pcall(function() req:InvokeServer(cmd) end) end
        if ds and not hiddenMode then pcall(function() ds:FireServer(cmd) end) end
    else
        if mod then pcall(function() mod:InvokeServer(cmd) end) end
        if ds and not hiddenMode then pcall(function() ds:FireServer(cmd) end) end
    end
    return true
end

local function f4_remote()
    if f1_remote() and not hiddenMode then return 0.05 end
    return 0.2
end

local selectedCopyPlayers = {}
local copyActive = false
local copyType = "normal"

local v9 = {
    [1]  = { name = "نسخ عادي",          commands = "/logs sa /re sa /nv sa /clogs sa" },
    [2]  = { name = "نسخ قوي",           commands = "/logs sa /re sa /nv sa /logs sa /re sa /logs sa" },
    [3]  = { name = "نسخ حلو",           commands = "/char sa miri !dog sa /sit sa /jp sa /tp sa /Titlepk sa فحبه" },
    [4]  = { name = "نسخ قوي 2",         commands = "/logs sa /re sa /res sa /nv sa /logs sa /re sa /res sa" },
    [5]  = { name = "نسخ حماية",         commands = "/logs sa /re sa /logs sa /re sa /logs sa /re sa" },
    [6]  = { name = "نسخ الهيد",         commands = "/explode sa /re sa /logs sa /explode sa /re sa /logs sa" },
    [7]  = { name = "نسخ الحمايه القويه", commands = "/re sa /res sa /logs sa /re sa /res sa /logs sa" },
    [8]  = { name = "نسخ غامض",          commands = "/clogs sa /explode sa /re sa /loopwarp sa /logs sa" },
    [9]  = { name = "نسخ هيد قوي",       commands = "/explode sa /clogs sa /re sa /logs sa /nv sa" },
    [10] = { name = "نسخ غامض قوي",      commands = "/explode sa /clogs sa /re sa /loopwarp sa /explode sa /logs sa" },
}

local copyScrolling = Instance.new("ScrollingFrame")
copyScrolling.Size = UDim2.new(1, 0, 1, 0)
copyScrolling.BackgroundTransparency = 1
copyScrolling.BorderSizePixel = 0
copyScrolling.ScrollBarThickness = 3
copyScrolling.ScrollBarImageColor3 = theme.Accent
copyScrolling.CanvasSize = UDim2.new(0, 0, 0, 920)
copyScrolling.ZIndex = 7
copyScrolling.Parent = copyPage

local frame3 = Instance.new("Frame")
frame3.Size = UDim2.new(1, -10, 0, 154)
frame3.Position = UDim2.new(0, 5, 0, 5)
frame3.BackgroundColor3 = theme.Secondary
frame3.BackgroundTransparency = 0.25
frame3.ZIndex = 8
frame3.Parent = copyScrolling
corner(frame3, 14)
stroke(frame3, theme.Border, 1.2)
gradient(frame3, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 90)

local textLabel4 = Instance.new("TextLabel")
textLabel4.Size = UDim2.new(1, -16, 0, 24)
textLabel4.Position = UDim2.new(0, 8, 0, 8)
textLabel4.BackgroundTransparency = 1
textLabel4.Text = "⚙️ اعدادات النسخ المتقدمة"
textLabel4.TextColor3 = theme.Accent
textLabel4.Font = Enum.Font.GothamBold
textLabel4.TextSize = 12
textLabel4.TextXAlignment = Enum.TextXAlignment.Left
textLabel4.ZIndex = 9
textLabel4.Parent = frame3

local frame4 = Instance.new("Frame")
frame4.Size = UDim2.new(1, -16, 0, 28)
frame4.Position = UDim2.new(0, 8, 0, 34)
frame4.BackgroundTransparency = 1
frame4.ZIndex = 9
frame4.Parent = frame3

local textButton2 = Instance.new("TextButton")
textButton2.Size = UDim2.new(0.32, 0, 1, 0)
textButton2.BackgroundColor3 = Color3.fromRGB(18, 52, 95)
textButton2.Text = "وهمي"
textButton2.TextColor3 = theme.Text
textButton2.Font = Enum.Font.GothamBold
textButton2.TextSize = 11
textButton2.ZIndex = 10
textButton2.Parent = frame4
corner(textButton2, 8)

local textButton3 = Instance.new("TextButton")
textButton3.Size = UDim2.new(0.32, 0, 1, 0)
textButton3.Position = UDim2.new(0.34, 0, 0, 0)
textButton3.BackgroundColor3 = theme.Btn
textButton3.Text = "عادي"
textButton3.TextColor3 = Color3.new(1, 1, 1)
textButton3.Font = Enum.Font.GothamBold
textButton3.TextSize = 11
textButton3.ZIndex = 10
textButton3.Parent = frame4
corner(textButton3, 8)

local textButton4 = Instance.new("TextButton")
textButton4.Size = UDim2.new(0.32, 0, 1, 0)
textButton4.Position = UDim2.new(0.68, 0, 0, 0)
textButton4.BackgroundColor3 = Color3.fromRGB(18, 52, 95)
textButton4.Text = "غامض"
textButton4.TextColor3 = theme.Text
textButton4.Font = Enum.Font.GothamBold
textButton4.TextSize = 11
textButton4.ZIndex = 10
textButton4.Parent = frame4
corner(textButton4, 8)

local textButton5 = Instance.new("TextButton")
textButton5.Size = UDim2.new(1, -16, 0, 26)
textButton5.Position = UDim2.new(0, 8, 0, 66)
textButton5.BackgroundColor3 = Color3.fromRGB(18, 52, 95)
textButton5.Text = "مخفي: OFF"
textButton5.TextColor3 = theme.Text
textButton5.Font = Enum.Font.GothamBold
textButton5.TextSize = 11
textButton5.ZIndex = 9
textButton5.Parent = frame3
corner(textButton5, 8)

local textButton6 = Instance.new("TextButton")
textButton6.Size = UDim2.new(1, -16, 0, 26)
textButton6.Position = UDim2.new(0, 8, 0, 96)
textButton6.BackgroundColor3 = Color3.fromRGB(18, 52, 95)
textButton6.Text = "وضع التنفيذ الثاني: OFF"
textButton6.TextColor3 = theme.Text
textButton6.Font = Enum.Font.GothamBold
textButton6.TextSize = 11
textButton6.ZIndex = 9
textButton6.Parent = frame3
corner(textButton6, 8)

local textButton7 = Instance.new("TextButton")
textButton7.Size = UDim2.new(1, -16, 0, 26)
textButton7.Position = UDim2.new(0, 8, 0, 124)
textButton7.BackgroundColor3 = Color3.fromRGB(18, 52, 95)
textButton7.Text = "النسخ اللا نهائي: OFF"
textButton7.TextColor3 = theme.Text
textButton7.Font = Enum.Font.GothamBold
textButton7.TextSize = 11
textButton7.ZIndex = 9
textButton7.Parent = frame3
corner(textButton7, 8)

local function updateCopySettingsUI()
    if copyType == "virtual" then
        textButton2.BackgroundColor3 = theme.Btn; textButton2.TextColor3 = Color3.new(1,1,1)
        textButton3.BackgroundColor3 = Color3.fromRGB(18,52,95); textButton3.TextColor3 = theme.Text
        textButton4.BackgroundColor3 = Color3.fromRGB(18,52,95); textButton4.TextColor3 = theme.Text
        gamedMode = false
    elseif copyType == "normal" then
        textButton3.BackgroundColor3 = theme.Btn; textButton3.TextColor3 = Color3.new(1,1,1)
        textButton2.BackgroundColor3 = Color3.fromRGB(18,52,95); textButton2.TextColor3 = theme.Text
        textButton4.BackgroundColor3 = Color3.fromRGB(18,52,95); textButton4.TextColor3 = theme.Text
        gamedMode = false
    elseif copyType == "gamed" then
        textButton4.BackgroundColor3 = theme.Btn; textButton4.TextColor3 = Color3.new(1,1,1)
        textButton2.BackgroundColor3 = Color3.fromRGB(18,52,95); textButton2.TextColor3 = theme.Text
        textButton3.BackgroundColor3 = Color3.fromRGB(18,52,95); textButton3.TextColor3 = theme.Text
        gamedMode = true
    end
    textButton5.BackgroundColor3 = hiddenMode and theme.Purple or Color3.fromRGB(18,52,95)
    textButton5.Text = hiddenMode and "مخفي: ON" or "مخفي: OFF"
    textButton6.BackgroundColor3 = secondExecutionMode and theme.Btn or Color3.fromRGB(18,52,95)
    textButton6.Text = secondExecutionMode and "وضع التنفيذ الثاني: ON" or "وضع التنفيذ الثاني: OFF"
    textButton7.BackgroundColor3 = infiniteCopy and theme.Btn or Color3.fromRGB(18,52,95)
    textButton7.Text = infiniteCopy and "النسخ اللا نهائي: ON" or "النسخ اللا نهائي: OFF"
end

textButton2.MouseButton1Click:Connect(function() copyType = "virtual"; updateCopySettingsUI() end)
textButton3.MouseButton1Click:Connect(function() copyType = "normal";  updateCopySettingsUI() end)
textButton4.MouseButton1Click:Connect(function() copyType = "gamed";   updateCopySettingsUI() end)
textButton5.MouseButton1Click:Connect(function() hiddenMode = not hiddenMode; updateCopySettingsUI() end)
textButton6.MouseButton1Click:Connect(function() secondExecutionMode = not secondExecutionMode; updateCopySettingsUI() end)
textButton7.MouseButton1Click:Connect(function() infiniteCopy = not infiniteCopy; updateCopySettingsUI() end)

local frame8 = Instance.new("Frame")
frame8.Size = UDim2.new(1, -10, 0, 96)
frame8.Position = UDim2.new(0, 5, 0, 167)
frame8.BackgroundColor3 = theme.Secondary
frame8.BackgroundTransparency = 0.25
frame8.ZIndex = 8
frame8.Parent = copyScrolling
corner(frame8, 14)
stroke(frame8, theme.Border, 1.2)
gradient(frame8, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 90)

local textLabel5 = Instance.new("TextLabel")
textLabel5.Size = UDim2.new(1, -16, 0, 24)
textLabel5.Position = UDim2.new(0, 8, 0, 6)
textLabel5.BackgroundTransparency = 1
textLabel5.Text = "💾 اللاعبين المحفوظين"
textLabel5.TextColor3 = theme.Accent
textLabel5.Font = Enum.Font.GothamBold
textLabel5.TextSize = 12
textLabel5.TextXAlignment = Enum.TextXAlignment.Left
textLabel5.ZIndex = 9
textLabel5.Parent = frame8

local frame9 = Instance.new("Frame")
frame9.Size = UDim2.new(1, -16, 0, 32)
frame9.Position = UDim2.new(0, 8, 0, 30)
frame9.BackgroundColor3 = Color3.fromRGB(8, 25, 48)
frame9.ZIndex = 9
frame9.Parent = frame8
corner(frame9, 8)
stroke(frame9, theme.Border, 1)

local scrollingFrame2 = Instance.new("ScrollingFrame")
scrollingFrame2.Size = UDim2.new(1, -6, 1, -6)
scrollingFrame2.Position = UDim2.new(0, 3, 0, 3)
scrollingFrame2.BackgroundTransparency = 1
scrollingFrame2.BorderSizePixel = 0
scrollingFrame2.ScrollBarThickness = 2
scrollingFrame2.ZIndex = 10
scrollingFrame2.Parent = frame9

local frame10 = Instance.new("Frame")
frame10.Size = UDim2.new(1, -16, 0, 26)
frame10.Position = UDim2.new(0, 8, 0, 66)
frame10.BackgroundTransparency = 1
frame10.ZIndex = 9
frame10.Parent = frame8

local textButton8 = Instance.new("TextButton")
textButton8.Size = UDim2.new(0.48, 0, 1, 0)
textButton8.BackgroundColor3 = theme.Btn
textButton8.Text = "حفظ"
textButton8.TextColor3 = Color3.new(1, 1, 1)
textButton8.Font = Enum.Font.GothamBold
textButton8.TextSize = 11
textButton8.ZIndex = 10
textButton8.Parent = frame10
corner(textButton8, 7)

local textButton9 = Instance.new("TextButton")
textButton9.Size = UDim2.new(0.48, 0, 1, 0)
textButton9.Position = UDim2.new(0.52, 0, 0, 0)
textButton9.BackgroundColor3 = theme.Error
textButton9.Text = "مسح"
textButton9.TextColor3 = Color3.new(1, 1, 1)
textButton9.Font = Enum.Font.GothamBold
textButton9.TextSize = 11
textButton9.ZIndex = 10
textButton9.Parent = frame10
corner(textButton9, 7)

local frame11 = Instance.new("Frame")
frame11.Size = UDim2.new(1, -10, 0, 174)
frame11.Position = UDim2.new(0, 5, 0, 271)
frame11.BackgroundColor3 = theme.Secondary
frame11.BackgroundTransparency = 0.25
frame11.ZIndex = 8
frame11.Parent = copyScrolling
corner(frame11, 14)
stroke(frame11, theme.Border, 1.2)
gradient(frame11, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 90)

local textLabel6 = Instance.new("TextLabel")
textLabel6.Size = UDim2.new(0.45, 0, 0, 24)
textLabel6.Position = UDim2.new(0, 8, 0, 5)
textLabel6.BackgroundTransparency = 1
textLabel6.Text = "👥 اللاعبين الحاليين"
textLabel6.TextColor3 = theme.Accent
textLabel6.Font = Enum.Font.GothamBold
textLabel6.TextSize = 12
textLabel6.TextXAlignment = Enum.TextXAlignment.Left
textLabel6.ZIndex = 9
textLabel6.Parent = frame11

local copyFilterBox = Instance.new("TextBox")
copyFilterBox.Size = UDim2.new(0.5, -10, 0, 22)
copyFilterBox.Position = UDim2.new(0.48, 0, 0, 6)
copyFilterBox.BackgroundColor3 = theme.Search
copyFilterBox.PlaceholderText = "فلتر..."
copyFilterBox.PlaceholderColor3 = theme.Text2
copyFilterBox.Text = ""
copyFilterBox.TextColor3 = theme.Text
copyFilterBox.Font = Enum.Font.Gotham
copyFilterBox.TextSize = 10
copyFilterBox.ClearTextOnFocus = false
copyFilterBox.ZIndex = 9
copyFilterBox.Parent = frame11
corner(copyFilterBox, 6)
stroke(copyFilterBox, theme.Border, 1)

local frame12 = Instance.new("Frame")
frame12.Size = UDim2.new(1, -16, 0, 82)
frame12.Position = UDim2.new(0, 8, 0, 32)
frame12.BackgroundColor3 = Color3.fromRGB(8, 25, 48)
frame12.ZIndex = 9
frame12.Parent = frame11
corner(frame12, 8)
stroke(frame12, theme.Border, 1)

local scrollingFrame3 = Instance.new("ScrollingFrame")
scrollingFrame3.Size = UDim2.new(1, -6, 1, -6)
scrollingFrame3.Position = UDim2.new(0, 3, 0, 3)
scrollingFrame3.BackgroundTransparency = 1
scrollingFrame3.BorderSizePixel = 0
scrollingFrame3.ScrollBarThickness = 2
scrollingFrame3.ZIndex = 10
scrollingFrame3.Parent = frame12

local frame13 = Instance.new("Frame")
frame13.Size = UDim2.new(1, -16, 0, 26)
frame13.Position = UDim2.new(0, 8, 0, 120)
frame13.BackgroundColor3 = Color3.fromRGB(12, 48, 72)
frame13.ZIndex = 9
frame13.Parent = frame11
corner(frame13, 8)
stroke(frame13, theme.Accent, 1)

local textLabel7 = Instance.new("TextLabel")
textLabel7.Size = UDim2.new(1, 0, 1, 0)
textLabel7.BackgroundTransparency = 1
textLabel7.Text = "لا يوجد مختارين"
textLabel7.TextColor3 = theme.Text
textLabel7.Font = Enum.Font.GothamBold
textLabel7.TextSize = 11
textLabel7.ZIndex = 10
textLabel7.Parent = frame13

local frame14 = Instance.new("Frame")
frame14.Size = UDim2.new(1, -10, 0, 28)
frame14.Position = UDim2.new(0, 5, 0, 453)
frame14.BackgroundColor3 = Color3.fromRGB(14, 110, 175)
frame14.ZIndex = 8
frame14.Parent = copyScrolling
corner(frame14, 8)
gradient(frame14, Color3.fromRGB(28, 145, 220), Color3.fromRGB(10, 75, 130), 90)

local textLabel8 = Instance.new("TextLabel")
textLabel8.Size = UDim2.new(1, 0, 1, 0)
textLabel8.BackgroundTransparency = 1
textLabel8.Text = "اللاعب النشط: لا يوجد"
textLabel8.TextColor3 = theme.Text
textLabel8.Font = Enum.Font.GothamBold
textLabel8.TextSize = 11
textLabel8.TextXAlignment = Enum.TextXAlignment.Center
textLabel8.ZIndex = 9
textLabel8.Parent = frame14

local frame15 = Instance.new("Frame")
frame15.Size = UDim2.new(1, -10, 0, 165)
frame15.Position = UDim2.new(0, 5, 0, 489)
frame15.BackgroundColor3 = theme.Secondary
frame15.BackgroundTransparency = 0.25
frame15.ZIndex = 8
frame15.Parent = copyScrolling
corner(frame15, 14)
stroke(frame15, theme.Border, 1.2)
gradient(frame15, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 90)

local textLabel9 = Instance.new("TextLabel")
textLabel9.Size = UDim2.new(1, -16, 0, 24)
textLabel9.Position = UDim2.new(0, 8, 0, 6)
textLabel9.BackgroundTransparency = 1
textLabel9.Text = "📋 تبويبات الأوامر السريعة"
textLabel9.TextColor3 = theme.Accent
textLabel9.Font = Enum.Font.GothamBold
textLabel9.TextSize = 12
textLabel9.TextXAlignment = Enum.TextXAlignment.Left
textLabel9.ZIndex = 9
textLabel9.Parent = frame15

local scrollingFrame4 = Instance.new("ScrollingFrame")
scrollingFrame4.Size = UDim2.new(1, -46, 0, 34)
scrollingFrame4.Position = UDim2.new(0, 8, 0, 32)
scrollingFrame4.BackgroundTransparency = 1
scrollingFrame4.BorderSizePixel = 0
scrollingFrame4.ScrollBarThickness = 2
scrollingFrame4.ScrollingDirection = Enum.ScrollingDirection.X
scrollingFrame4.ZIndex = 9
scrollingFrame4.Parent = frame15

local uiListLayout = Instance.new("UIListLayout")
uiListLayout.FillDirection = Enum.FillDirection.Horizontal
uiListLayout.Padding = UDim.new(0, 4)
uiListLayout.Parent = scrollingFrame4

uiListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    pcall(function()
        scrollingFrame4.CanvasSize = UDim2.new(0, uiListLayout.AbsoluteContentSize.X + 10, 0, 0)
    end)
end)

local textButton10 = Instance.new("TextButton")
textButton10.Size = UDim2.new(0, 34, 0, 32)
textButton10.Position = UDim2.new(1, -40, 0, 32)
textButton10.BackgroundColor3 = theme.Btn
textButton10.Text = "+"
textButton10.TextColor3 = Color3.new(1, 1, 1)
textButton10.Font = Enum.Font.GothamBold
textButton10.TextSize = 18
textButton10.ZIndex = 9
textButton10.Parent = frame15
corner(textButton10, 8)

local textBox = Instance.new("TextBox")
textBox.Size = UDim2.new(1, -16, 0, 52)
textBox.Position = UDim2.new(0, 8, 0, 72)
textBox.BackgroundColor3 = Color3.fromRGB(7, 22, 42)
textBox.TextColor3 = theme.Accent2
textBox.Font = Enum.Font.Gotham
textBox.TextSize = 11
textBox.TextWrapped = true
textBox.TextXAlignment = Enum.TextXAlignment.Center
textBox.ClearTextOnFocus = false
textBox.ZIndex = 9
textBox.Parent = frame15
corner(textBox, 8)
stroke(textBox, theme.Border, 1)

local textButton11 = Instance.new("TextButton")
textButton11.Size = UDim2.new(0.47, 0, 0, 28)
textButton11.Position = UDim2.new(0, 8, 0, 130)
textButton11.BackgroundColor3 = theme.Purple
textButton11.Text = "حفظ الإعدادات"
textButton11.TextColor3 = Color3.new(1, 1, 1)
textButton11.Font = Enum.Font.GothamBold
textButton11.TextSize = 11
textButton11.ZIndex = 9
textButton11.Parent = frame15
corner(textButton11, 8)

local resetConfigBtn = Instance.new("TextButton")
resetConfigBtn.Size = UDim2.new(0.47, 0, 0, 28)
resetConfigBtn.Position = UDim2.new(0.51, 0, 0, 130)
resetConfigBtn.BackgroundColor3 = Color3.fromRGB(16, 48, 92)
resetConfigBtn.Text = "إعادة ضبط"
resetConfigBtn.TextColor3 = theme.Accent2
resetConfigBtn.Font = Enum.Font.GothamBold
resetConfigBtn.TextSize = 11
resetConfigBtn.ZIndex = 9
resetConfigBtn.Parent = frame15
corner(resetConfigBtn, 8)
stroke(resetConfigBtn, theme.Border, 1)

local frame16 = Instance.new("Frame")
frame16.Size = UDim2.new(0, 300, 0, 170)
frame16.Position = UDim2.new(0.5, -150, 0.5, -85)
frame16.BackgroundColor3 = theme.Main
frame16.BorderSizePixel = 0
frame16.Visible = false
frame16.ZIndex = 100
frame16.Parent = screenGui
corner(frame16, 16)
stroke(frame16, theme.Accent, 2)
createFrameGlow(frame16, theme.Neon)

local textLabel10 = Instance.new("TextLabel")
textLabel10.Size = UDim2.new(1, 0, 0, 36)
textLabel10.BackgroundColor3 = theme.Secondary
textLabel10.Text = "❄️ إضافة تبويب جديد"
textLabel10.TextColor3 = theme.Accent
textLabel10.Font = Enum.Font.GothamBold
textLabel10.TextSize = 14
textLabel10.ZIndex = 101
textLabel10.Parent = frame16
corner(textLabel10, 16)

local textBox2 = Instance.new("TextBox")
textBox2.Size = UDim2.new(1, -24, 0, 32)
textBox2.Position = UDim2.new(0, 12, 0, 42)
textBox2.PlaceholderText = "اسم التبويب..."
textBox2.Text = ""
textBox2.BackgroundColor3 = Color3.fromRGB(10, 30, 58)
textBox2.TextColor3 = theme.Text
textBox2.ZIndex = 101
textBox2.Parent = frame16
corner(textBox2, 8)

local textBox3 = Instance.new("TextBox")
textBox3.Size = UDim2.new(1, -24, 0, 52)
textBox3.Position = UDim2.new(0, 12, 0, 80)
textBox3.PlaceholderText = "الأوامر المفصولة..."
textBox3.Text = ""
textBox3.BackgroundColor3 = Color3.fromRGB(10, 30, 58)
textBox3.TextColor3 = theme.Text
textBox3.MultiLine = true
textBox3.ZIndex = 101
textBox3.Parent = frame16
corner(textBox3, 8)

local textButton12 = Instance.new("TextButton")
textButton12.Size = UDim2.new(0, 110, 0, 30)
textButton12.Position = UDim2.new(0.5, -55, 0, 135)
textButton12.BackgroundColor3 = theme.Btn
textButton12.Text = "إضافة"
textButton12.TextColor3 = Color3.new(1, 1, 1)
textButton12.ZIndex = 101
textButton12.Parent = frame16
corner(textButton12, 8)

local textButton13 = Instance.new("TextButton")
textButton13.Size = UDim2.new(0, 26, 0, 26)
textButton13.Position = UDim2.new(1, -32, 0, 5)
textButton13.BackgroundColor3 = theme.Error
textButton13.Text = "✕"
textButton13.TextColor3 = Color3.new(1, 1, 1)
textButton13.ZIndex = 101
textButton13.Parent = frame16
corner(textButton13, 8)
textButton13.MouseButton1Click:Connect(function() frame16.Visible = false end)

local colorPalette = {
    Color3.fromRGB(14, 135, 215), Color3.fromRGB(37, 99, 235),
    Color3.fromRGB(2, 132, 199),  Color3.fromRGB(29, 78, 216),
    Color3.fromRGB(56, 189, 248), Color3.fromRGB(3, 105, 161),
    Color3.fromRGB(30, 64, 175),  Color3.fromRGB(14, 165, 233),
    Color3.fromRGB(23, 37, 84),   Color3.fromRGB(125, 211, 252),
}

local tabButtonsList = {}
local activeTabIdx = nil

local function selectTab(idx)
    for i, btn in ipairs(tabButtonsList) do
        if i == idx then
            btn.BackgroundColor3 = theme.Btn
        elseif i <= 10 then
            btn.BackgroundColor3 = colorPalette[i]
        else
            btn.BackgroundColor3 = Color3.fromRGB(20, 58, 105)
        end
    end
    activeTabIdx = idx
    if idx <= 10 then
        textBox.Text = v9[idx].commands
    else
        local customIdx = idx - 10
        if customTabs[customIdx] then
            textBox.Text = customTabs[customIdx].commands
        end
    end
end

local refreshTabs
refreshTabs = function()
    for _, btn in ipairs(tabButtonsList) do btn:Destroy() end
    tabButtonsList = {}
    activeTabIdx = nil

    for i = 1, 10 do
        local idx = i
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 86, 0, 32)
        btn.BackgroundColor3 = colorPalette[idx]
        btn.Text = v9[idx].name
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 9
        btn.ZIndex = 10
        btn.Parent = scrollingFrame4
        corner(btn, 7)
        btn.MouseButton1Click:Connect(function() selectTab(idx) end)
        tabButtonsList[idx] = btn
    end

    for i, customTab in ipairs(customTabs) do
        local idx = 10 + i
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 86, 0, 32)
        btn.BackgroundColor3 = Color3.fromRGB(20, 58, 105)
        btn.Text = customTab.name
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 9
        btn.ZIndex = 10
        btn.Parent = scrollingFrame4
        corner(btn, 7)

        local delBtn = Instance.new("TextButton")
        delBtn.Size = UDim2.new(0, 18, 0, 18)
        delBtn.Position = UDim2.new(1, -20, 0, 7)
        delBtn.BackgroundColor3 = theme.Error
        delBtn.Text = "×"
        delBtn.TextColor3 = Color3.new(1, 1, 1)
        delBtn.ZIndex = 11
        delBtn.Parent = btn
        corner(delBtn, 5)

        delBtn.MouseButton1Click:Connect(function()
            table.remove(customTabs, i)
            saveConfig()
            refreshTabs()
        end)
        btn.MouseButton1Click:Connect(function() selectTab(idx) end)
        tabButtonsList[idx] = btn
    end

    if activeTabIdx and activeTabIdx <= #tabButtonsList then
        selectTab(activeTabIdx)
    elseif #tabButtonsList > 0 then
        selectTab(1)
    end
end

textButton11.MouseButton1Click:Connect(function()
    if activeTabIdx and activeTabIdx > 10 then
        local cIdx = activeTabIdx - 10
        if customTabs[cIdx] then
            customTabs[cIdx].commands = textBox.Text
        end
    end
    saveConfig()
    textButton11.Text = "تم الحفظ!"
    task.wait(1)
    textButton11.Text = "حفظ الإعدادات"
end)

local updateSavedPlayersList
local updateCurrentPlayersList
local updateSelectedCountText

resetConfigBtn.MouseButton1Click:Connect(function()
    overlayTransparency = DEFAULT_TRANSPARENCY
    savedCopyPlayers = {}
    customTabs = {}
    applyBgOpacity()
    saveConfig()
    refreshTabs()
    updateSavedPlayersList()
    showNotification("تمت إعادة ضبط الإعدادات للوضع الافتراضي", theme.Accent, 2)
end)

textButton12.MouseButton1Click:Connect(function()
    if textBox2.Text ~= "" and textBox3.Text ~= "" then
        table.insert(customTabs, { name = textBox2.Text, commands = textBox3.Text })
        saveConfig()
        refreshTabs()
        textBox2.Text = ""
        textBox3.Text = ""
        frame16.Visible = false
    end
end)
textButton10.MouseButton1Click:Connect(function() frame16.Visible = true end)

local frame17 = Instance.new("Frame")
frame17.Size = UDim2.new(1, -10, 0, 166)
frame17.Position = UDim2.new(0, 5, 0, 664)
frame17.BackgroundColor3 = theme.Secondary
frame17.BackgroundTransparency = 0.25
frame17.ZIndex = 8
frame17.Parent = copyScrolling
corner(frame17, 14)
stroke(frame17, theme.Border, 1.2)
gradient(frame17, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 90)

local textButton17 = Instance.new("TextButton")
textButton17.Size = UDim2.new(0.92, 0, 0, 34)
textButton17.Position = UDim2.new(0.04, 0, 0.04, 0)
textButton17.BackgroundColor3 = theme.Btn
textButton17.Text = "تفعيل النسخ"
textButton17.TextColor3 = Color3.new(1, 1, 1)
textButton17.ZIndex = 9
textButton17.Parent = frame17
corner(textButton17, 8)

local textButton18 = Instance.new("TextButton")
textButton18.Size = UDim2.new(0.92, 0, 0, 34)
textButton18.Position = UDim2.new(0.04, 0, 0.28, 0)
textButton18.BackgroundColor3 = theme.Btn
textButton18.Text = "سبام نسخ مشرف :OFF"
textButton18.TextColor3 = Color3.new(1, 1, 1)
textButton18.ZIndex = 9
textButton18.Parent = frame17
corner(textButton18, 8)

local textButton19 = Instance.new("TextButton")
textButton19.Size = UDim2.new(0.92, 0, 0, 34)
textButton19.Position = UDim2.new(0.04, 0, 0.52, 0)
textButton19.BackgroundColor3 = theme.Btn
textButton19.Text = "سبام اوامر غامض :OFF"
textButton19.TextColor3 = Color3.new(1, 1, 1)
textButton19.ZIndex = 9
textButton19.Parent = frame17
corner(textButton19, 8)

local textButton20 = Instance.new("TextButton")
textButton20.Size = UDim2.new(0.92, 0, 0, 32)
textButton20.Position = UDim2.new(0.04, 0, 0.76, 0)
textButton20.BackgroundColor3 = theme.Error
textButton20.Text = "إيقاف طارئ"
textButton20.TextColor3 = Color3.new(1, 1, 1)
textButton20.ZIndex = 9
textButton20.Parent = frame17
corner(textButton20, 8)

local function getShortName(name)
    if copyType == "virtual" then return name end
    return name:sub(1, 3)
end

local function getFourPlayers()
    local list = {}
    for k in pairs(selectedCopyPlayers) do table.insert(list, k) end
    if #list >= 4 then return list[1], list[2], list[3], list[4]
    elseif #list == 3 then return list[1], list[2], list[3]
    elseif #list == 2 then return list[1], list[2]
    elseif #list == 1 then return list[1], list[1], list[1], list[1]
    else return nil end
end

local function getFirstActivePlayer()
    for k in pairs(savedCopyPlayers) do
        for _, p in ipairs(players:GetPlayers()) do
            if p.Name == k then return k end
        end
    end
    for k in pairs(selectedCopyPlayers) do
        for _, p in ipairs(players:GetPlayers()) do
            if p.Name == k then return k end
        end
    end
    return nil
end

updateSelectedCountText = function()
    local count = 0
    for _ in pairs(selectedCopyPlayers) do count = count + 1 end
    if count == 0 then textLabel7.Text = "لا يوجد مختارين"
    elseif count == 1 then textLabel7.Text = "مختار: " .. next(selectedCopyPlayers)
    else textLabel7.Text = count .. " مختارين" end
end

updateSavedPlayersList = function()
    for _, child in ipairs(scrollingFrame2:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    local count = 0
    for k in pairs(savedCopyPlayers) do
        local name = k
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -6, 0, 22)
        btn.Position = UDim2.new(0, 3, 0, count * 24 + 3)
        btn.BackgroundColor3 = theme.Btn
        btn.Text = name
        btn.TextColor3 = Color3.new(1, 1, 1)
        btn.ZIndex = 11
        btn.Parent = scrollingFrame2
        corner(btn, 5)
        btn.MouseButton1Click:Connect(function()
            selectedCopyPlayers[name] = true
            updateCurrentPlayersList()
            updateSelectedCountText()
        end)
        btn.MouseButton2Click:Connect(function()
            savedCopyPlayers[name] = nil
            saveConfig()
            updateSavedPlayersList()
        end)
        count = count + 1
    end
    scrollingFrame2.CanvasSize = UDim2.new(0, 0, 0, count * 24 + 6)
end

local activePlayerName, fallbackPlayer

local function checkDisconnectedPlayers()
    local toRemove = {}
    for k in pairs(selectedCopyPlayers) do
        local found = false
        for _, p in ipairs(players:GetPlayers()) do
            if p.Name == k then found = true; break end
        end
        if not found then table.insert(toRemove, k) end
    end
    for _, name in ipairs(toRemove) do
        selectedCopyPlayers[name] = nil
        if activePlayerName == name then
            activePlayerName = nil
            textLabel8.Text = "اللاعب النشط: خرج"
        end
    end
    if #toRemove > 0 then updateCurrentPlayersList(); updateSelectedCountText() end
end

updateCurrentPlayersList = function()
    for _, child in ipairs(scrollingFrame3:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    local q = string.lower(copyFilterQuery or "")
    local count = 0
    for _, p in ipairs(players:GetPlayers()) do
        if p ~= localPlayer then
            local matched = (q == "")
                or string.find(string.lower(p.Name), q, 1, true)
                or string.find(string.lower(p.DisplayName), q, 1, true)
            if matched then
                local btn = Instance.new("TextButton")
                btn.Size = UDim2.new(1, -6, 0, 22)
                btn.Position = UDim2.new(0, 3, 0, count * 24 + 3)
                if selectedCopyPlayers[p.Name] then
                    btn.BackgroundColor3 = theme.Btn
                    btn.Text = "✓ " .. p.Name
                else
                    btn.BackgroundColor3 = Color3.fromRGB(16, 52, 95)
                    btn.Text = p.Name
                end
                btn.TextColor3 = Color3.new(1, 1, 1)
                btn.ZIndex = 11
                btn.Parent = scrollingFrame3
                corner(btn, 5)
                btn.MouseButton1Click:Connect(function()
                    if selectedCopyPlayers[p.Name] then selectedCopyPlayers[p.Name] = nil
                    else selectedCopyPlayers[p.Name] = true end
                    updateCurrentPlayersList(); updateSelectedCountText()
                end)
                count = count + 1
            end
        end
    end
    scrollingFrame3.CanvasSize = UDim2.new(0, 0, 0, count * 24 + 6)
end

copyFilterBox:GetPropertyChangedSignal("Text"):Connect(function()
    copyFilterQuery = copyFilterBox.Text
    updateCurrentPlayersList()
end)

textButton8.MouseButton1Click:Connect(function()
    for k in pairs(selectedCopyPlayers) do savedCopyPlayers[k] = true end
    saveConfig()
    updateSavedPlayersList()
end)

textButton9.MouseButton1Click:Connect(function()
    savedCopyPlayers = {}
    saveConfig()
    updateSavedPlayersList()
end)

local spamAdminThread, spamGamedThread, copyMainLoopThread

textButton18.MouseButton1Click:Connect(function()
    copySpamAdminActive = not copySpamAdminActive
    if copySpamAdminActive then
        if spamAdminThread then pcall(function() task.cancel(spamAdminThread) end) end
        textButton18.Text = "سبام نسخ مشرف :ON"
        textButton18.BackgroundColor3 = theme.Success
        spamAdminThread = task.spawn(function()
            while copySpamAdminActive do
                local target = getFirstActivePlayer()
                if target or infiniteCopy then
                    if not target then target = fallbackPlayer or "Player" end
                    if copyType == "virtual" then target = getShortName(target) end
                    f3_remote((v3_cmds[math.random(1, #v3_cmds)]:gsub(" sa", " " .. target)))
                end
                task.wait(0.3)
            end
        end)
    else
        textButton18.Text = "سبام نسخ مشرف :OFF"
        textButton18.BackgroundColor3 = theme.Btn
        if spamAdminThread then pcall(function() task.cancel(spamAdminThread) end); spamAdminThread = nil end
    end
end)

textButton19.MouseButton1Click:Connect(function()
    copySpamGamedActive = not copySpamGamedActive
    if copySpamGamedActive then
        if spamGamedThread then pcall(function() task.cancel(spamGamedThread) end) end
        textButton19.Text = "سبام اوامر غامض :ON"
        textButton19.BackgroundColor3 = theme.Success
        spamGamedThread = task.spawn(function()
            while copySpamGamedActive do
                local target = getFirstActivePlayer()
                if target or infiniteCopy then
                    if not target then target = fallbackPlayer or "Player" end
                    if copyType == "virtual" then target = getShortName(target) end
                    f3_remote((v4_cmds[math.random(1, #v4_cmds)]:gsub(" sa", " " .. target)))
                end
                task.wait(0.3)
            end
        end)
    else
        textButton19.Text = "سبام اوامر غامض :OFF"
        textButton19.BackgroundColor3 = theme.Btn
        if spamGamedThread then pcall(function() task.cancel(spamGamedThread) end); spamGamedThread = nil end
    end
end)

textButton17.MouseButton1Click:Connect(function()
    if copyActive then
        copyActive = false
        if copyMainLoopThread then pcall(function() task.cancel(copyMainLoopThread) end); copyMainLoopThread = nil end
        textButton17.Text = "تفعيل النسخ"
        textButton17.BackgroundColor3 = theme.Btn
        activePlayerName = nil; textLabel8.Text = "اللاعب النشط: متوقف"; fallbackPlayer = nil
        return
    end

    checkDisconnectedPlayers()

    if not gamedMode then
        local target = getFirstActivePlayer()
        if not target then
            if infiniteCopy and fallbackPlayer then
                target = fallbackPlayer
            else
                textButton17.Text = "اختر لاعب!"
                task.wait(1)
                textButton17.Text = "تفعيل النسخ"
                return
            end
        end
        activePlayerName = target; fallbackPlayer = target
        textLabel8.Text = "اللاعب النشط: " .. activePlayerName
    else
        local p1, p2 = getFourPlayers()
        if not p1 then
            if infiniteCopy and fallbackPlayer then
                p1 = fallbackPlayer
            else
                textButton17.Text = "اختر لاعبين!"
                task.wait(1)
                textButton17.Text = "تفعيل النسخ"
                return
            end
        end
        if p1 then fallbackPlayer = p1 end
        textLabel8.Text = "غامض: " .. (p1 or "") .. (p2 and " + " .. p2 or "")
    end

    local cmdsList = {}
    for match in textBox.Text:gmatch("[^\r\n]+") do
        if match ~= "" then table.insert(cmdsList, match) end
    end

    copyActive = true
    textButton17.Text = "إيقاف النسخ"
    textButton17.BackgroundColor3 = theme.Error

    copyMainLoopThread = task.spawn(function()
        while copyActive do
            if not gamedMode then
                local found = false
                for _, p in ipairs(players:GetPlayers()) do
                    if p.Name == activePlayerName then found = true; break end
                end
                if not found and not infiniteCopy then
                    checkDisconnectedPlayers()
                    local nextP = getFirstActivePlayer()
                    if not nextP then
                        copyActive = false
                        textButton17.Text = "تفعيل النسخ"
                        textButton17.BackgroundColor3 = theme.Btn
                        activePlayerName = nil; textLabel8.Text = "انتهى الجميع"
                        break
                    else
                        activePlayerName = nextP; fallbackPlayer = nextP
                        textLabel8.Text = "اللاعب النشط: " .. activePlayerName
                    end
                end

                local short = getShortName(activePlayerName or fallbackPlayer or "Player")
                for _, cmd in ipairs(cmdsList) do
                    if not copyActive then break end
                    f3_remote((cmd:gsub(" sa", " " .. short)))
                    task.wait(f4_remote())
                end
                task.wait(0.1)
            else
                local p1, p2 = getFourPlayers()
                if not p1 and not infiniteCopy then
                    copyActive = false
                    textButton17.Text = "تفعيل النسخ"
                    textButton17.BackgroundColor3 = theme.Btn
                    textLabel8.Text = "انتهى الجميع"
                    break
                end
                if not p1 and infiniteCopy then p1 = fallbackPlayer or "Player" end
                if p1 then fallbackPlayer = p1 end

                local combined = { p1 and p1:sub(1, 3) or "Player" }
                if p2 then table.insert(combined, p2:sub(1, 3)) end
                local cStr = table.concat(combined, ",")

                for _, cmd in ipairs(cmdsList) do
                    if not copyActive then break end
                    f3_remote((cmd:gsub("sa,sa,sa,sa", cStr):gsub("sa,sa,sa", cStr):gsub("sa,sa", cStr):gsub("sa", cStr)))
                    task.wait(f4_remote())
                end
                textLabel8.Text = "غامض: " .. cStr
                task.wait(0.1)
            end
        end
    end)
end)

textButton20.MouseButton1Click:Connect(function()
    copyActive = false
    copySpamAdminActive = false
    copySpamGamedActive = false
    if copyMainLoopThread then pcall(function() task.cancel(copyMainLoopThread) end); copyMainLoopThread = nil end
    if spamAdminThread then pcall(function() task.cancel(spamAdminThread) end); spamAdminThread = nil end
    if spamGamedThread then pcall(function() task.cancel(spamGamedThread) end); spamGamedThread = nil end
    textButton17.Text = "تفعيل النسخ"
    textButton17.BackgroundColor3 = theme.Btn
    textButton18.Text = "سبام نسخ مشرف :OFF"
    textButton18.BackgroundColor3 = theme.Btn
    textButton19.Text = "سبام اوامر غامض :OFF"
    textButton19.BackgroundColor3 = theme.Btn
    textLabel8.Text = "اللاعب النشط: متوقف"
    showNotification("تم الإيقاف الطارئ وتنظيف المهام", theme.Error, 2)
end)

task.spawn(function()
    while screenGui and screenGui.Parent do
        task.wait(2)
        pcall(function()
            checkDisconnectedPlayers()
            if copyPage.Visible then updateCurrentPlayersList() end
        end)
    end
end)

pcall(updateCopySettingsUI)
pcall(refreshTabs)
pcall(updateCurrentPlayersList)
pcall(updateSavedPlayersList)
pcall(updateSelectedCountText)
textBox.Text = v9[1].commands

-- ═════════════════════════════════════════════════════════════════════════════
-- TAB 4: AFK WALKER
-- ═════════════════════════════════════════════════════════════════════════════
local antiAFKActive = false
local antiAFKConnection = nil
local lastActivity = os.time()
local afkStartTime = nil
local activityInterval = 300

local afkContainer = Instance.new("Frame")
afkContainer.Size = UDim2.new(1, 0, 1, 0)
afkContainer.BackgroundColor3 = theme.Card
afkContainer.BackgroundTransparency = 0.25
afkContainer.ClipsDescendants = true
afkContainer.ZIndex = 7
afkContainer.Parent = afkPage
corner(afkContainer, 14)
stroke(afkContainer, theme.Border, 1.2)
gradient(afkContainer, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 90)

local ToggleAFKBtn = Instance.new("TextButton")
ToggleAFKBtn.Size = UDim2.new(1, -24, 0, 48)
ToggleAFKBtn.Position = UDim2.new(0, 12, 0, 20)
ToggleAFKBtn.Text = "تفعيل مضاد AFK"
ToggleAFKBtn.TextColor3 = theme.Text
ToggleAFKBtn.Font = Enum.Font.GothamBold
ToggleAFKBtn.TextSize = 13
ToggleAFKBtn.BackgroundColor3 = theme.Btn
ToggleAFKBtn.BorderSizePixel = 0
ToggleAFKBtn.AutoButtonColor = false
ToggleAFKBtn.ZIndex = 8
ToggleAFKBtn.Parent = afkContainer
corner(ToggleAFKBtn, 10)
createFrameGlow(ToggleAFKBtn, theme.Neon)

local LockBtn = Instance.new("TextButton")
LockBtn.Size = UDim2.new(1, -24, 0, 42)
LockBtn.Position = UDim2.new(0, 12, 0, 80)
LockBtn.Text = "🔒 قفل الواجهة (Lock)"
LockBtn.TextColor3 = theme.Text
LockBtn.Font = Enum.Font.GothamBold
LockBtn.TextSize = 12
LockBtn.BackgroundColor3 = theme.Error
LockBtn.BorderSizePixel = 0
LockBtn.AutoButtonColor = false
LockBtn.ZIndex = 8
LockBtn.Parent = afkContainer
corner(LockBtn, 10)

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, 0, 0, 26)
StatusLabel.Position = UDim2.new(0, 0, 0, 134)
StatusLabel.Text = "الحالة: غير مفعل"
StatusLabel.TextColor3 = theme.Text2
StatusLabel.Font = Enum.Font.GothamBold
StatusLabel.TextSize = 12
StatusLabel.BackgroundTransparency = 1
StatusLabel.TextXAlignment = Enum.TextXAlignment.Center
StatusLabel.ZIndex = 8
StatusLabel.Parent = afkContainer

local TimerLabel = Instance.new("TextLabel")
TimerLabel.Size = UDim2.new(1, 0, 0, 24)
TimerLabel.Position = UDim2.new(0, 0, 0, 164)
TimerLabel.Text = "مدة التفعيل: 00:00  |  آخر نبضة: --"
TimerLabel.TextColor3 = theme.Accent2
TimerLabel.Font = Enum.Font.GothamBold
TimerLabel.TextSize = 11
TimerLabel.BackgroundTransparency = 1
TimerLabel.TextXAlignment = Enum.TextXAlignment.Center
TimerLabel.ZIndex = 8
TimerLabel.Parent = afkContainer

local LockScreen = Instance.new("Frame")
LockScreen.Size = UDim2.new(1, 0, 1, 0)
LockScreen.Position = UDim2.new(0, 0, 0, 0)
LockScreen.BackgroundColor3 = theme.Main
LockScreen.ZIndex = 50
LockScreen.Visible = false
LockScreen.Parent = afkContainer
corner(LockScreen, 14)

local LockTitle = Instance.new("TextLabel")
LockTitle.Size = UDim2.new(1, 0, 0, 30)
LockTitle.Position = UDim2.new(0, 0, 0, 45)
LockTitle.Text = "WALKER - LOCKED"
LockTitle.TextColor3 = theme.Error
LockTitle.Font = Enum.Font.GothamBold
LockTitle.TextSize = 16
LockTitle.BackgroundTransparency = 1
LockTitle.ZIndex = 51
LockTitle.TextXAlignment = Enum.TextXAlignment.Center
LockTitle.Parent = LockScreen

local UnlockBtn = Instance.new("TextButton")
UnlockBtn.Size = UDim2.new(0, 160, 0, 42)
UnlockBtn.Position = UDim2.new(0.5, -80, 0, 95)
UnlockBtn.Text = "فتح (Unlock)"
UnlockBtn.TextColor3 = theme.Text
UnlockBtn.Font = Enum.Font.GothamBold
UnlockBtn.TextSize = 13
UnlockBtn.BackgroundColor3 = theme.Error
UnlockBtn.BorderSizePixel = 0
UnlockBtn.AutoButtonColor = false
UnlockBtn.ZIndex = 51
UnlockBtn.Parent = LockScreen
corner(UnlockBtn, 8)

ToggleAFKBtn.MouseButton1Click:Connect(function()
    sound(12221967, 0.35)
    antiAFKActive = not antiAFKActive
    if antiAFKActive then
        afkStartTime = os.time()
        lastActivity = os.time()
        ToggleAFKBtn.Text = "إيقاف مضاد AFK"
        ToggleAFKBtn.BackgroundColor3 = theme.Error
        StatusLabel.Text = "الحالة: مفعل"
        StatusLabel.TextColor3 = theme.Success
        showNotification("WALKER Anti AFK activated!", theme.Success, 3)

        antiAFKConnection = runService.Heartbeat:Connect(function()
            if os.time() - lastActivity >= activityInterval then
                lastActivity = os.time()
                pcall(function()
                    if virtualInputManager then
                        virtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
                        task.wait(0.05)
                        virtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
                    end
                end)
            end
        end)
    else
        afkStartTime = nil
        ToggleAFKBtn.Text = "تفعيل مضاد AFK"
        ToggleAFKBtn.BackgroundColor3 = theme.Btn
        StatusLabel.Text = "الحالة: غير مفعل"
        StatusLabel.TextColor3 = theme.Text2
        TimerLabel.Text = "مدة التفعيل: 00:00  |  آخر نبضة: --"
        if antiAFKConnection then
            antiAFKConnection:Disconnect()
            antiAFKConnection = nil
        end
        showNotification("WALKER Anti AFK deactivated!", theme.Error, 3)
    end
end)

task.spawn(function()
    while screenGui and screenGui.Parent do
        task.wait(1)
        if antiAFKActive and afkStartTime then
            local elapsed = os.time() - afkStartTime
            local mins = math.floor(elapsed / 60)
            local secs = elapsed % 60
            local sincePulse = os.time() - lastActivity
            TimerLabel.Text = string.format("مدة التفعيل: %02d:%02d  |  آخر نبضة: منذ %ds", mins, secs, sincePulse)
        end
    end
end)

LockBtn.MouseButton1Click:Connect(function()
    sound(12221967, 0.35)
    isLocked = true
    LockScreen.Visible = true
    syncToggleLockAppearance()
    showNotification("WALKER Hub Locked", theme.Warn, 2)
end)

UnlockBtn.MouseButton1Click:Connect(function()
    sound(12221967, 0.35)
    isLocked = false
    LockScreen.Visible = false
    syncToggleLockAppearance()
    showNotification("WALKER Hub Unlocked", theme.Success, 2)
end)

-- ═════════════════════════════════════════════════════════════════════════════
-- TAB 5: DOG & CHAR PANEL
-- ═════════════════════════════════════════════════════════════════════════════
local dogCard = Instance.new("Frame")
dogCard.Size = UDim2.new(1, -4, 0, 270)
dogCard.Position = UDim2.new(0, 2, 0, 5)
dogCard.BackgroundColor3 = theme.Card
dogCard.BackgroundTransparency = 0.25
dogCard.ZIndex = 7
dogCard.Parent = dogCharPage
corner(dogCard, 14)
stroke(dogCard, theme.Border, 1.2)
gradient(dogCard, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 90)

local dogTitle = Instance.new("TextLabel")
dogTitle.Size = UDim2.new(1, -20, 0, 28)
dogTitle.Position = UDim2.new(0, 10, 0, 10)
dogTitle.Text = "🛡️ حماية DOG و CHAR"
dogTitle.TextColor3 = theme.Accent
dogTitle.Font = Enum.Font.GothamBold
dogTitle.TextSize = 13
dogTitle.TextXAlignment = Enum.TextXAlignment.Left
dogTitle.BackgroundTransparency = 1
dogTitle.ZIndex = 8
dogTitle.Parent = dogCard

local skinInput = Instance.new("TextBox")
skinInput.Size = UDim2.new(1, -20, 0, 32)
skinInput.Position = UDim2.new(0, 10, 0, 45)
skinInput.BackgroundColor3 = theme.Search
skinInput.PlaceholderText = "اسم السكن (اختياري)"
skinInput.PlaceholderColor3 = theme.Text2
skinInput.Text = ""
skinInput.TextColor3 = theme.Text
skinInput.ZIndex = 8
skinInput.Parent = dogCard
corner(skinInput, 8)
stroke(skinInput, theme.Border, 1)

local btnSkinProt = Instance.new("TextButton")
btnSkinProt.Size = UDim2.new(0.47, -5, 0, 36)
btnSkinProt.Position = UDim2.new(0, 10, 0, 85)
btnSkinProt.Text = "حماية السكن"
btnSkinProt.Font = Enum.Font.GothamBold
btnSkinProt.TextSize = 12
btnSkinProt.TextColor3 = theme.Text
btnSkinProt.BackgroundColor3 = theme.Error
btnSkinProt.ZIndex = 8
btnSkinProt.Parent = dogCard
corner(btnSkinProt, 8)

local btnSkinSpam = Instance.new("TextButton")
btnSkinSpam.Size = UDim2.new(0.47, -5, 0, 36)
btnSkinSpam.Position = UDim2.new(0.53, 0, 0, 85)
btnSkinSpam.Text = "سبام سكن"
btnSkinSpam.Font = Enum.Font.GothamBold
btnSkinSpam.TextSize = 12
btnSkinSpam.TextColor3 = theme.Text
btnSkinSpam.BackgroundColor3 = theme.Btn
btnSkinSpam.ZIndex = 8
btnSkinSpam.Parent = dogCard
corner(btnSkinSpam, 8)

local btnAntiDog = Instance.new("TextButton")
btnAntiDog.Size = UDim2.new(1, -20, 0, 36)
btnAntiDog.Position = UDim2.new(0, 10, 0, 130)
btnAntiDog.Text = "ANTI DOG"
btnAntiDog.Font = Enum.Font.GothamBold
btnAntiDog.TextSize = 12
btnAntiDog.TextColor3 = theme.Text
btnAntiDog.BackgroundColor3 = theme.Error
btnAntiDog.ZIndex = 8
btnAntiDog.Parent = dogCard
corner(btnAntiDog, 8)

local lblProtStatus = Instance.new("TextLabel")
lblProtStatus.Size = UDim2.new(0.47, -5, 0, 20)
lblProtStatus.Position = UDim2.new(0, 10, 0, 175)
lblProtStatus.Text = "حماية: OFF"
lblProtStatus.Font = Enum.Font.GothamBold
lblProtStatus.TextSize = 11
lblProtStatus.TextColor3 = theme.Text2
lblProtStatus.TextXAlignment = Enum.TextXAlignment.Left
lblProtStatus.BackgroundTransparency = 1
lblProtStatus.ZIndex = 8
lblProtStatus.Parent = dogCard

local lblSpamStatus = Instance.new("TextLabel")
lblSpamStatus.Size = UDim2.new(0.47, -5, 0, 20)
lblSpamStatus.Position = UDim2.new(0.53, 0, 0, 175)
lblSpamStatus.Text = "سبام: OFF"
lblSpamStatus.Font = Enum.Font.GothamBold
lblSpamStatus.TextSize = 11
lblSpamStatus.TextColor3 = theme.Text2
lblSpamStatus.TextXAlignment = Enum.TextXAlignment.Left
lblSpamStatus.BackgroundTransparency = 1
lblSpamStatus.ZIndex = 8
lblSpamStatus.Parent = dogCard

local lblDogStatus = Instance.new("TextLabel")
lblDogStatus.Size = UDim2.new(1, -20, 0, 20)
lblDogStatus.Position = UDim2.new(0, 10, 0, 205)
lblDogStatus.Text = "DOG: OFF"
lblDogStatus.Font = Enum.Font.GothamBold
lblDogStatus.TextSize = 11
lblDogStatus.TextColor3 = theme.Text2
lblDogStatus.TextXAlignment = Enum.TextXAlignment.Left
lblDogStatus.BackgroundTransparency = 1
lblDogStatus.ZIndex = 8
lblDogStatus.Parent = dogCard

local function checkChangeSkin()
    if not replicatedStorage:FindFirstChild("ChangeSkin") then return false end
    return true
end

local function cleanHumanoidAnimations()
    if not localPlayer.Character then return 0 end
    local humanoid = localPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return 0 end
    for _, value in pairs(humanoid:GetPlayingAnimationTracks()) do
        pcall(function() value:Stop(); value:Destroy() end)
    end
    local animator = humanoid:FindFirstChildOfClass("Animator")
    if animator then
        for _, value2 in pairs(animator:GetChildren()) do
            if value2:IsA("AnimationController") then pcall(function() value2:Destroy() end) end
        end
    end
    humanoid.WalkSpeed = 16
    humanoid.JumpPower = 50
    humanoid:ChangeState(Enum.HumanoidStateType.Running)
    return 1
end

local dogCharV1, dogCharV2, dogCharV3 = false, false, false
local conn1, conn2, conn3

btnSkinProt.MouseButton1Click:Connect(function()
    dogCharV1 = not dogCharV1
    if dogCharV1 then
        btnSkinProt.BackgroundColor3 = theme.Success
        lblProtStatus.Text = "حماية: ON"
        lblProtStatus.TextColor3 = theme.Success
        conn1 = runService.Heartbeat:Connect(function()
            if dogCharV1 then task.wait(0.2); if dogCharV1 then checkChangeSkin() end end
        end)
    else
        btnSkinProt.BackgroundColor3 = theme.Error
        lblProtStatus.Text = "حماية: OFF"
        lblProtStatus.TextColor3 = theme.Text2
        if conn1 then conn1:Disconnect(); conn1 = nil end
    end
end)

btnSkinSpam.MouseButton1Click:Connect(function()
    dogCharV3 = not dogCharV3
    if dogCharV3 then
        btnSkinSpam.BackgroundColor3 = theme.Success
        lblSpamStatus.Text = "سبام: ON"
        lblSpamStatus.TextColor3 = theme.Success
        conn2 = runService.Heartbeat:Connect(function()
            if dogCharV3 then task.wait(0.5); if dogCharV3 then checkChangeSkin() end end
        end)
    else
        btnSkinSpam.BackgroundColor3 = theme.Btn
        lblSpamStatus.Text = "سبام: OFF"
        lblSpamStatus.TextColor3 = theme.Text2
        if conn2 then conn2:Disconnect(); conn2 = nil end
    end
end)

btnAntiDog.MouseButton1Click:Connect(function()
    dogCharV2 = not dogCharV2
    if dogCharV2 then
        cleanHumanoidAnimations()
        btnAntiDog.BackgroundColor3 = theme.Success
        lblDogStatus.Text = "DOG: ON"
        lblDogStatus.TextColor3 = theme.Success
        conn3 = runService.Heartbeat:Connect(function()
            if not dogCharV2 then return end
            cleanHumanoidAnimations()
            task.wait(1)
        end)
    else
        btnAntiDog.BackgroundColor3 = theme.Error
        lblDogStatus.Text = "DOG: OFF"
        lblDogStatus.TextColor3 = theme.Text2
        if conn3 then conn3:Disconnect(); conn3 = nil end
    end
end)

-- ═════════════════════════════════════════════════════════════════════════════
-- TAB 6: ADVANCED PROTECTION SYSTEM
-- ═════════════════════════════════════════════════════════════════════════════
local protectionActive = false
local explodeProtActive = false
local instantKillProtActive = false
local dogMiriProtActive = false
local mapCopyProtActive = false
local noticesHidden = false
local blurDone = false
local alertDone = false
local topBarDone = false
local savedNVName = nil
local savedTplName = nil
local protectedRefs = {}
local execClientName = nil
local execClientRef = nil
local noticesRef = nil
local hiddenCopyGuis = {}

local function destroyObject(obj)
    pcall(function()
        if obj:IsA("Script") or obj:IsA("LocalScript") or obj:IsA("ModuleScript") then
            obj.Enabled = false
            if obj.Name == "CreateAlert" then obj.Name = "1CreateAlert" end
            obj.Name = obj.Name .. "_DEAD"
        else
            if obj.Name == "CreateAlert" then obj.Name = "1CreateAlert" end
        end
        obj:Destroy()
    end)
end

local function removeBlurs()
    if blurDone then return end
    for _, v in ipairs(lighting:GetChildren()) do
        if v.Name == "Blur" or v:IsA("BlurEffect") then destroyObject(v) end
    end
    for _, v in ipairs(game:GetDescendants()) do
        if v.Name == "Blur" or v:IsA("BlurEffect") then destroyObject(v) end
    end
    blurDone = true
end

local function removeAlerts()
    if alertDone then return end
    for _, v in ipairs(game:GetDescendants()) do
        if v.Name == "CreateAlert" then destroyObject(v) end
    end
    alertDone = true
end

local function removeTopBar()
    if topBarDone then return end
    for _, v in ipairs(game:GetDescendants()) do
        if v.Name == "CustomTopBar" then destroyObject(v) end
    end
    topBarDone = true
end

local function findNotices()
    for _, v in ipairs(game:GetDescendants()) do
        if v.Name == "Notices" then return v end
    end
    return nil
end

local function hideNotices()
    noticesRef = findNotices()
    if not noticesRef then return false end
    pcall(function()
        if noticesRef:IsA("GuiObject") then noticesRef.Name = "1Notices" end
    end)
    noticesHidden = true
    return true
end

local function showNotices()
    for _, v in ipairs(game:GetDescendants()) do
        if v.Name == "1Notices" then
            pcall(function() v.Name = "Notices" end)
            noticesHidden = false
            return true
        end
    end
    return false
end

local function stabilizeCharacterState()
    local char = localPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        pcall(function()
            if hum.Health > 0 and hum.Health < hum.MaxHealth then
                hum.Health = hum.MaxHealth
            end
            if hum:GetState() == Enum.HumanoidStateType.Dead then
                hum:ChangeState(Enum.HumanoidStateType.Running)
            end
        end)
    end
end

runService.Heartbeat:Connect(function()
    if instantKillProtActive then stabilizeCharacterState() end
    if dogMiriProtActive then cleanHumanoidAnimations() end
end)

local function setMapCopyProtection(enabled)
    mapCopyProtActive = enabled
    pcall(function()
        local pg = localPlayer:FindFirstChild("PlayerGui")
        if pg then
            for _, gui in ipairs(pg:GetChildren()) do
                if gui ~= screenGui and (string.find(string.lower(gui.Name), "save") or string.find(string.lower(gui.Name), "copy") or string.find(string.lower(gui.Name), "map")) then
                    if gui:IsA("ScreenGui") then
                        if enabled then
                            hiddenCopyGuis[gui] = gui.Enabled
                            gui.Enabled = false
                        elseif hiddenCopyGuis[gui] ~= nil then
                            gui.Enabled = hiddenCopyGuis[gui]
                            hiddenCopyGuis[gui] = nil
                        end
                    end
                end
            end
        end
    end)
end

workspace.DescendantAdded:Connect(function(descendant)
    if descendant:IsA("Explosion") and explodeProtActive then
        pcall(function()
            local char = localPlayer.Character
            if char and char.PrimaryPart then
                if (descendant.Position - char.PrimaryPart.Position).Magnitude < 25 then
                    descendant.Position = Vector3.new(0, -9999, 0)
                    descendant:Destroy()
                end
            end
        end)
    end
end)

local function renameExecClient()
    local hub = replicatedStorage:FindFirstChild("HDAdminHDClient")
    if not hub then return false end
    local signals = hub:FindFirstChild("Signals")
    if not signals then return false end
    local ref = signals:FindFirstChild("ExecuteClientCommand")
    if not ref then return false end
    execClientName = ref.Name
    execClientRef = ref
    ref.Name = "1ExecuteClientCommand"
    return true
end

local function restoreExecClient()
    if execClientRef and execClientName then
        pcall(function() execClientRef.Name = execClientName end)
    else
        local hub = replicatedStorage:FindFirstChild("HDAdminHDClient")
        if hub then
            local assets = hub:FindFirstChild("Assets")
            local nv = assets and assets:FindFirstChild("1NightVision")
            if nv then nv.Name = "NightVision" end
        end
    end
    execClientName = nil
    execClientRef = nil
    protectedRefs = {}
end

local function activateProtection()
    removeBlurs()
    removeAlerts()
    removeTopBar()
    renameExecClient()

    pcall(function()
        local hub = replicatedStorage:FindFirstChild("HDAdminHDClient")
        if hub then
            local assets = hub:FindFirstChild("Assets")
            if assets then
                local nv = assets:FindFirstChild("NightVision")
                if nv then
                    savedNVName = nv.Name
                    protectedRefs.nightVision = nv
                    nv.Name = "1NightVision"
                end
            end
        end
        local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
        local hdInterface = playerGui and playerGui:FindFirstChild("HDAdminInterface")
        if hdInterface then
            local templates = hdInterface:FindFirstChild("MenuTemplates")
            if templates then
                local tpl = templates:FindFirstChild("Template5")
                if tpl then
                    savedTplName = tpl.Name
                    protectedRefs.template = tpl
                    tpl.Name = "Template_Protected"
                end
            end
        end
    end)

    protectionActive = true
    showNotification("WALKER PROTECTION ACTIVATED", theme.Success, 2)
end

local function deactivateProtection()
    if protectedRefs.nightVision and savedNVName then
        pcall(function() protectedRefs.nightVision.Name = savedNVName end)
    end
    if protectedRefs.template and savedTplName then
        pcall(function() protectedRefs.template.Name = savedTplName end)
    end
    restoreExecClient()
    savedNVName = nil
    savedTplName = nil
    protectionActive = false
    showNotification("WALKER PROTECTION DEACTIVATED", theme.Error, 2)
end

local protHeaderLbl = Instance.new("TextLabel")
protHeaderLbl.Size = UDim2.new(1, 0, 0, 26)
protHeaderLbl.Position = UDim2.new(0, 0, 0, 4)
protHeaderLbl.Text = "🛡️ نظام الحماية الشاملة وضد الهجمات"
protHeaderLbl.TextColor3 = theme.Accent
protHeaderLbl.Font = Enum.Font.GothamBold
protHeaderLbl.TextSize = 13
protHeaderLbl.TextXAlignment = "Left"
protHeaderLbl.BackgroundTransparency = 1
protHeaderLbl.ZIndex = 7
protHeaderLbl.Parent = protPage

local protCard = Instance.new("Frame")
protCard.Size = UDim2.new(1, 0, 0, 150)
protCard.Position = UDim2.new(0, 0, 0, 34)
protCard.BackgroundColor3 = theme.Card
protCard.BackgroundTransparency = 0.25
protCard.ZIndex = 7
protCard.Parent = protPage
corner(protCard, 14)
stroke(protCard, theme.Border, 1.2)
gradient(protCard, Color3.fromRGB(16, 48, 92), Color3.fromRGB(9, 25, 48), 90)

local mainProtBtn = Instance.new("TextButton")
mainProtBtn.Size = UDim2.new(1, -20, 0, 46)
mainProtBtn.Position = UDim2.new(0, 10, 0, 14)
mainProtBtn.BackgroundColor3 = theme.Accent
mainProtBtn.Text = "تشغيل الحماية الشاملة (START)"
mainProtBtn.TextColor3 = Color3.fromRGB(7, 22, 42)
mainProtBtn.Font = Enum.Font.GothamBold
mainProtBtn.TextSize = 13
mainProtBtn.ZIndex = 8
mainProtBtn.Parent = protCard
corner(mainProtBtn, 12)
stroke(mainProtBtn, theme.Glow, 1.5)
gradient(mainProtBtn, theme.Accent2, theme.Accent, 90)

local protStatusLbl = Instance.new("TextLabel")
protStatusLbl.Size = UDim2.new(1, 0, 0, 20)
protStatusLbl.Position = UDim2.new(0, 0, 0, 68)
protStatusLbl.Text = "الحالة: متوقفة (INACTIVE)"
protStatusLbl.TextColor3 = theme.Error
protStatusLbl.Font = Enum.Font.GothamBold
protStatusLbl.TextSize = 11
protStatusLbl.BackgroundTransparency = 1
protStatusLbl.TextXAlignment = Enum.TextXAlignment.Center
protStatusLbl.ZIndex = 8
protStatusLbl.Parent = protCard

local protInfoLbl = Instance.new("TextLabel")
protInfoLbl.Size = UDim2.new(1, 0, 0, 25)
protInfoLbl.Position = UDim2.new(0, 0, 0, 104)
protInfoLbl.Text = "يحمي من: NightVision · Blur · Alerts · TopBar"
protInfoLbl.TextColor3 = theme.Text2
protInfoLbl.Font = Enum.Font.Gotham
protInfoLbl.TextSize = 10
protInfoLbl.BackgroundTransparency = 1
protInfoLbl.TextXAlignment = Enum.TextXAlignment.Center
protInfoLbl.ZIndex = 8
protInfoLbl.Parent = protCard

mainProtBtn.MouseButton1Click:Connect(function()
    if protectionActive then
        deactivateProtection()
        mainProtBtn.Text = "تشغيل الحماية الشاملة (START)"
        mainProtBtn.BackgroundColor3 = theme.Accent
        protStatusLbl.Text = "الحالة: متوقفة (INACTIVE)"
        protStatusLbl.TextColor3 = theme.Error
    else
        activateProtection()
        mainProtBtn.Text = "إيقاف الحماية الشاملة (STOP)"
        mainProtBtn.BackgroundColor3 = theme.Success
        protStatusLbl.Text = "الحالة: مفعلة بالكامل (ACTIVE)"
        protStatusLbl.TextColor3 = theme.Success
    end
end)

local function makeFeatureProtBtn(name, yOff, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 40)
    b.Position = UDim2.new(0, 0, 0, yOff)
    b.BackgroundColor3 = theme.Secondary
    b.BackgroundTransparency = 0.2
    b.Text = name .. " : OFF"
    b.TextColor3 = theme.Text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.ZIndex = 7
    b.Parent = protPage
    corner(b, 12)
    stroke(b, theme.Border, 1.2)
    local active = false
    b.MouseButton1Click:Connect(function()
        active = not active
        b.BackgroundColor3 = active and theme.Success or theme.Secondary
        b.Text = name .. " : " .. (active and "ON" or "OFF")
        callback(active)
    end)
    return b
end

makeFeatureProtBtn("🔒 حماية من Kill الفوري", 194, function(s)
    instantKillProtActive = s
    if s then stabilizeCharacterState() end
    showNotification(s and "INSTANT KILL PROTECTION ON" or "INSTANT KILL PROTECTION OFF", s and theme.Success or theme.Error, 1.5)
end)

makeFeatureProtBtn("💥 حماية من الانفجارات (Explode)", 240, function(s)
    explodeProtActive = s
    showNotification(s and "EXPLODE PROTECTION ON" or "EXPLODE PROTECTION OFF", s and theme.Success or theme.Error, 1.5)
end)

makeFeatureProtBtn("🐕 حماية من هجمات Dog + Miri", 286, function(s)
    dogMiriProtActive = s
    if s then cleanHumanoidAnimations() end
    showNotification(s and "DOG + MIRI PROTECTION ON" or "DOG + MIRI PROTECTION OFF", s and theme.Success or theme.Error, 1.5)
end)

makeFeatureProtBtn("🗺️ حماية من نسخ الخريطة", 332, function(s)
    setMapCopyProtection(s)
    showNotification(s and "MAP COPY PROTECTION ON" or "MAP COPY PROTECTION OFF", s and theme.Success or theme.Error, 1.5)
end)

makeFeatureProtBtn("📢 إخفاء إشعارات الأدمن (Notices)", 378, function(s)
    noticesHidden = s
    if s then hideNotices() else showNotices() end
    showNotification(s and "NOTICES HIDDEN" or "NOTICES SHOWN", s and theme.Success or theme.Error, 1.5)
end)

-- ═════════════════════════════════════════════════════════════════════════════
-- TOGGLE & UI VISIBILITY LOGIC + CONTROL.JSON LOOP
-- ═════════════════════════════════════════════════════════════════════════════
local isOpen = false

toggleBtn.MouseButton1Click:Connect(function()
    if isLocked then
        showNotification("الواجهة مقفلة! افتح القفل من تبويب AFK", theme.Warn, 2)
        return
    end
    sound(12221967, 0.25)
    updateResponsiveScale()
    isOpen = not isOpen
    if isOpen then
        mainFrame.Visible = true
        mainFrame.Size = UDim2.new(0, 0, 0, 0)
        pcall(function()
            tweenService:Create(mainFrame, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                Size = UDim2.new(0, 400, 0, 650),
                Position = UDim2.new(0.5, -200, 0.5, -325)
            }):Play()
        end)
        pcall(updateHideList)
    else
        pcall(function()
            tweenService:Create(mainFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                Size = UDim2.new(0, 0, 0, 0),
                Position = UDim2.new(0.5, 0, 0.5, 0)
            }):Play()
        end)
        task.wait(0.2)
        mainFrame.Visible = false
    end
    syncToggleLockAppearance()
end)

task.spawn(function()
    task.wait(1)
    pcall(applyControlJson)
    while screenGui and screenGui.Parent do
        task.wait(20)
        pcall(applyControlJson)
    end
end)

print("❄️ WALKER Winter Hub (Full Suite + control.json Commands) Loaded Successfully!")
