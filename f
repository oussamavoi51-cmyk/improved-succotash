-- ═══════════════════════════════════════════════════════════════
--  ANTI-BAT CHASE AIMBOT  (K7 Mini Style)
--  Chases targets even when they use Anti-Bat velocity tricks
-- ═══════════════════════════════════════════════════════════════

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LP = Players.LocalPlayer

-- ═══════════════════════════════════════════════════════════════
--  STATE
-- ═══════════════════════════════════════════════════════════════
local State = {
    enabled = false,
    autoSwing = true,
    chaseSpeed = 58,          -- How fast you chase
    swingCooldown = false,
    targetDistance = 30,      -- Max distance to target
    predictionTime = 0.14,    -- How far ahead to predict
}

-- ═══════════════════════════════════════════════════════════════
--  KEYBINDS
-- ═══════════════════════════════════════════════════════════════
local Keys = {
    toggle = Enum.KeyCode.X,      -- Toggle aimbot
    swing = Enum.KeyCode.Q,       -- Manual swing
}

-- ═══════════════════════════════════════════════════════════════
--  VARIABLES
-- ═══════════════════════════════════════════════════════════════
local aimbotConnection = nil
local lastSwingTime = 0
local SWING_DELAY = 0.08
local currentTarget = nil

-- ═══════════════════════════════════════════════════════════════
--  FIND ANY TOOL (Bat/Slap)
-- ═══════════════════════════════════════════════════════════════
local function findAnyTool()
    local char = LP.Character
    if not char then return nil end
    
    -- Check equipped tools
    for _, tool in ipairs(char:GetChildren()) do
        if tool:IsA("Tool") then
            local name = tool.Name:lower()
            if name:find("bat") or name:find("slap") or name:find("sword") then
                return tool
            end
        end
    end
    
    -- Check backpack
    local bp = LP:FindFirstChild("Backpack")
    if bp then
        for _, tool in ipairs(bp:GetChildren()) do
            if tool:IsA("Tool") then
                local name = tool.Name:lower()
                if name:find("bat") or name:find("slap") or name:find("sword") then
                    return tool
                end
            end
        end
    end
    
    -- If no bat found, equip any tool
    if bp then
        for _, tool in ipairs(bp:GetChildren()) do
            if tool:IsA("Tool") then
                return tool
            end
        end
    end
    
    return nil
end

-- ═══════════════════════════════════════════════════════════════
--  FIND CLOSEST TARGET (with velocity prediction)
-- ═══════════════════════════════════════════════════════════════
local function getClosestTarget()
    local char = LP.Character
    if not char then return nil end
    
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    
    local closest = nil
    local closestDist = math.huge
    local myPos = root.Position
    
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LP then
            local targetChar = player.Character
            if targetChar then
                local targetRoot = targetChar:FindFirstChild("HumanoidRootPart")
                local targetHum = targetChar:FindFirstChildOfClass("Humanoid")
                
                if targetRoot and targetHum and targetHum.Health > 0 then
                    -- Get current position and velocity
                    local targetPos = targetRoot.Position
                    local targetVel = targetRoot.AssemblyLinearVelocity
                    
                    -- PREDICT where they'll be (THIS COUNTERS ANTI-BAT!)
                    local predictedPos = targetPos + (targetVel * State.predictionTime)
                    
                    -- Check distance to PREDICTED position
                    local dist = (myPos - predictedPos).Magnitude
                    
                    if dist < closestDist and dist < State.targetDistance then
                        closestDist = dist
                        closest = {
                            player = player,
                            root = targetRoot,
                            hum = targetHum,
                            position = targetPos,
                            velocity = targetVel,
                            predictedPos = predictedPos,
                            distance = dist
                        }
                    end
                end
            end
        end
    end
    
    return closest
end

-- ═══════════════════════════════════════════════════════════════
--  SWING BAT
-- ═══════════════════════════════════════════════════════════════
local function swingBat()
    if State.swingCooldown then return end
    State.swingCooldown = true
    
    pcall(function()
        local char = LP.Character
        if not char then return end
        
        local tool = findAnyTool()
        if tool then
            -- Equip if not already equipped
            if tool.Parent ~= char then
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum then
                    pcall(function() hum:EquipTool(tool) end)
                end
            end
            
            -- Try to swing
            local remote = tool:FindFirstChildOfClass("RemoteEvent")
            if remote then
                pcall(function() remote:FireServer() end)
            else
                pcall(function() tool:Activate() end)
            end
        end
    end)
    
    task.delay(SWING_DELAY, function()
        State.swingCooldown = false
    end)
end

-- ═══════════════════════════════════════════════════════════════
--  MAIN AIMBOT LOOP (THE SECRET SAUCE)
-- ═══════════════════════════════════════════════════════════════
local function startAimbot()
    if aimbotConnection then
        aimbotConnection:Disconnect()
        aimbotConnection = nil
    end
    
    aimbotConnection = RunService.RenderStepped:Connect(function()
        if not State.enabled then return end
        
        local char = LP.Character
        if not char then return end
        
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then return end
        
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        
        -- Find closest target
        local target = getClosestTarget()
        if not target then return end
        currentTarget = target
        
        -- ═══════════════════════════════════════════════════════
        --  STEP 1: PREDICT TARGET POSITION
        --  This is what beats Anti-Bat!
        -- ═══════════════════════════════════════════════════════
        local myPos = root.Position
        local targetPos = target.position
        local targetVel = target.velocity
        
        -- Predict where they'll be (countering velocity tricks)
        local predictedPos = targetPos + (targetVel * State.predictionTime)
        
        -- Add look vector offset for better tracking
        local lookOffset = target.root.CFrame.LookVector * 0.3
        predictedPos = predictedPos + lookOffset
        
        -- ═══════════════════════════════════════════════════════
        --  STEP 2: CALCULATE CHASE DIRECTION
        -- ═══════════════════════════════════════════════════════
        local direction = predictedPos - myPos
        local flatDir = Vector3.new(direction.X, 0, direction.Z)
        
        if flatDir.Magnitude > 0.1 then
            flatDir = flatDir.Unit
        else
            flatDir = Vector3.zero
        end
        
        -- ═══════════════════════════════════════════════════════
        --  STEP 3: HEIGHT CONTROL (Jump to their level)
        -- ═══════════════════════════════════════════════════════
        local desiredHeight = targetPos.Y + 3.7
        local yVel = (desiredHeight - myPos.Y) * 19.5 + targetVel.Y * 0.8
        
        -- If on ground, jump higher
        if hum.FloorMaterial ~= Enum.Material.Air then
            yVel = math.max(yVel, 13)
        end
        
        -- Clamp Y velocity
        yVel = math.clamp(yVel, -70, 110)
        
        -- ═══════════════════════════════════════════════════════
        --  STEP 4: APPLY CHASE VELOCITY
        --  THIS OVERRIDES ANTI-BAT!
        -- ═══════════════════════════════════════════════════════
        local desiredVel = Vector3.new(
            flatDir.X * State.chaseSpeed,
            yVel,
            flatDir.Z * State.chaseSpeed
        )
        
        -- Smoothly interpolate velocity (no teleporting)
        root.AssemblyLinearVelocity = root.AssemblyLinearVelocity:Lerp(desiredVel, 0.8)
        
        -- ═══════════════════════════════════════════════════════
        --  STEP 5: 3D TILT (Dark Hub Style - Looks Natural)
        -- ═══════════════════════════════════════════════════════
        local speed3 = targetVel.Magnitude
        local predictTime = math.clamp(speed3 / 150, 0.05, 0.2)
        local tiltPredictedPos = targetPos + targetVel * predictTime
        
        local toPredict = tiltPredictedPos - myPos
        if toPredict.Magnitude > 0.1 then
            local goalCF = CFrame.lookAt(myPos, tiltPredictedPos)
            local curCF = root.CFrame
            local diffCF = curCF:Inverse() * goalCF
            
            local rx, ry, rz = diffCF:ToEulerAnglesXYZ()
            rx = math.clamp(rx, -2.5, 2.5)
            ry = math.clamp(ry, -2.5, 2.5)
            rz = math.clamp(rz, -2.5, 2.5)
            
            local tiltSpeed = 42
            root.AssemblyAngularVelocity = root.CFrame:VectorToWorldSpace(
                Vector3.new(rx * tiltSpeed, ry * tiltSpeed, rz * tiltSpeed)
            )
        end
        
        -- ═══════════════════════════════════════════════════════
        --  STEP 6: AUTO SWING
        -- ═══════════════════════════════════════════════════════
        if State.autoSwing then
            local now = tick()
            if now - lastSwingTime > SWING_DELAY then
                swingBat()
                lastSwingTime = now
            end
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════
--  STOP AIMBOT
-- ═══════════════════════════════════════════════════════════════
local function stopAimbot()
    if aimbotConnection then
        aimbotConnection:Disconnect()
        aimbotConnection = nil
    end
    currentTarget = nil
    
    -- Reset velocity
    local char = LP.Character
    if char then
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.AutoRotate = true
        end
    end
end

-- ═══════════════════════════════════════════════════════════════
--  TOGGLE AIMBOT
-- ═══════════════════════════════════════════════════════════════
local function toggleAimbot()
    State.enabled = not State.enabled
    
    if State.enabled then
        startAimbot()
        print("🟢 Chase Aimbot ENABLED!")
    else
        stopAimbot()
        print("🔴 Chase Aimbot DISABLED")
    end
end

-- ═══════════════════════════════════════════════════════════════
--  GUI
-- ═══════════════════════════════════════════════════════════════
local function createGUI()
    -- Clean old GUI
    local old = game:GetService("CoreGui"):FindFirstChild("ChaseAimbotGUI")
    if old then old:Destroy() end
    
    local gui = Instance.new("ScreenGui")
    gui.Name = "ChaseAimbotGUI"
    gui.ResetOnSpawn = false
    gui.Parent = game:GetService("CoreGui")
    
    -- Main Frame
    local main = Instance.new("Frame", gui)
    main.Size = UDim2.new(0, 220, 0, 75)
    main.Position = UDim2.new(0.5, -110, 0.5, -40)
    main.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
    main.BorderSizePixel = 0
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
    
    local stroke = Instance.new("UIStroke", main)
    stroke.Color = Color3.fromRGB(40, 40, 40)
    stroke.Thickness = 1
    
    -- Title
    local title = Instance.new("TextLabel", main)
    title.Size = UDim2.new(1, 0, 0, 28)
    title.Position = UDim2.new(0, 10, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "⚡ CHASE AIMBOT ⚡"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Font = Enum.Font.GothamBlack
    title.TextSize = 11
    title.TextXAlignment = Enum.TextXAlignment.Left
    
    -- Status dot
    local statusDot = Instance.new("Frame", main)
    statusDot.Size = UDim2.new(0, 8, 0, 8)
    statusDot.Position = UDim2.new(1, -30, 0.5, -4)
    statusDot.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
    statusDot.BorderSizePixel = 0
    Instance.new("UICorner", statusDot).CornerRadius = UDim.new(0, 4)
    
    -- Row
    local row = Instance.new("Frame", main)
    row.Size = UDim2.new(1, -20, 0, 35)
    row.Position = UDim2.new(0, 10, 0, 32)
    row.BackgroundColor3 = Color3.fromRGB(14, 14, 14)
    row.BorderSizePixel = 0
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
    Instance.new("UIStroke", row).Color = Color3.fromRGB(40, 40, 40)
    
    -- Label
    local label = Instance.new("TextLabel", row)
    label.Size = UDim2.new(0, 80, 1, 0)
    label.Position = UDim2.new(0, 10, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = "Chase Aimbot"
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.Font = Enum.Font.GothamBold
    label.TextSize = 10
    label.TextXAlignment = Enum.TextXAlignment.Left
    
    -- Status text
    local statusText = Instance.new("TextLabel", row)
    statusText.Size = UDim2.new(0, 30, 1, 0)
    statusText.Position = UDim2.new(1, -80, 0, 0)
    statusText.BackgroundTransparency = 1
    statusText.Text = "OFF"
    statusText.TextColor3 = Color3.fromRGB(150, 150, 150)
    statusText.Font = Enum.Font.GothamBold
    statusText.TextSize = 10
    
    -- Keybind display
    local keyDisplay = Instance.new("TextLabel", row)
    keyDisplay.Size = UDim2.new(0, 30, 1, 0)
    keyDisplay.Position = UDim2.new(1, -45, 0, 0)
    keyDisplay.BackgroundTransparency = 1
    keyDisplay.Text = "X"
    keyDisplay.TextColor3 = Color3.fromRGB(255, 100, 100)
    keyDisplay.Font = Enum.Font.GothamBold
    keyDisplay.TextSize = 10
    
    -- Pill toggle
    local pillBg = Instance.new("Frame", row)
    pillBg.Size = UDim2.new(0, 30, 0, 16)
    pillBg.Position = UDim2.new(1, -105, 0.5, -8)
    pillBg.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    pillBg.BorderSizePixel = 0
    Instance.new("UICorner", pillBg).CornerRadius = UDim.new(0, 8)
    
    local pillDot = Instance.new("Frame", pillBg)
    pillDot.Size = UDim2.new(0, 10, 0, 10)
    pillDot.Position = UDim2.new(0, 3, 0.5, -5)
    pillDot.BackgroundColor3 = Color3.fromRGB(100, 100, 100)
    pillDot.BorderSizePixel = 0
    Instance.new("UICorner", pillDot).CornerRadius = UDim.new(0, 3)
    
    -- Click handler
    local toggleBtn = Instance.new("TextButton", row)
    toggleBtn.Size = UDim2.new(1, 0, 1, 0)
    toggleBtn.BackgroundTransparency = 1
    toggleBtn.Text = ""
    
    toggleBtn.MouseButton1Click:Connect(function()
        State.enabled = not State.enabled
        
        if State.enabled then
            startAimbot()
            statusDot.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
            statusText.Text = "ON"
            statusText.TextColor3 = Color3.fromRGB(255, 100, 100)
            TweenService:Create(pillBg, TweenInfo.new(0.2), {
                BackgroundColor3 = Color3.fromRGB(255, 100, 100)
            }):Play()
            TweenService:Create(pillDot, TweenInfo.new(0.2, Enum.EasingStyle.Back), {
                Position = UDim2.new(1, -13, 0.5, -5),
                BackgroundColor3 = Color3.fromRGB(0, 0, 0)
            }):Play()
            TweenService:Create(stroke, TweenInfo.new(0.2), {
                Color = Color3.fromRGB(255, 100, 100)
            }):Play()
        else
            stopAimbot()
            statusDot.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
            statusText.Text = "OFF"
            statusText.TextColor3 = Color3.fromRGB(150, 150, 150)
            TweenService:Create(pillBg, TweenInfo.new(0.2), {
                BackgroundColor3 = Color3.fromRGB(45, 45, 45)
            }):Play()
            TweenService:Create(pillDot, TweenInfo.new(0.2, Enum.EasingStyle.Back), {
                Position = UDim2.new(0, 3, 0.5, -5),
                BackgroundColor3 = Color3.fromRGB(100, 100, 100)
            }):Play()
            TweenService:Create(stroke, TweenInfo.new(0.2), {
                Color = Color3.fromRGB(40, 40, 40)
            }):Play()
        end
    end)
    
    -- Dragging
    local dragging, dragStart, mainStart = false, nil, nil
    main.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = inp.Position
            mainStart = main.Position
        end
    end)
    main.InputChanged:Connect(function(inp)
        if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = inp.Position - dragStart
            main.Position = UDim2.new(
                mainStart.X.Scale,
                mainStart.X.Offset + delta.X,
                mainStart.Y.Scale,
                mainStart.Y.Offset + delta.Y
            )
        end
    end)
    main.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════
--  KEYBIND HANDLER
-- ═══════════════════════════════════════════════════════════════
UserInputService.InputBegan:Connect(function(inp, gameProcessed)
    if gameProcessed then return end
    
    if inp.KeyCode == Keys.toggle then
        toggleAimbot()
    end
    
    if inp.KeyCode == Keys.swing and State.enabled then
        swingBat()
    end
end)

-- ═══════════════════════════════════════════════════════════════
--  INIT
-- ═══════════════════════════════════════════════════════════════
createGUI()

print("⚡ Anti-Bat Chase Aimbot Loaded!")
print("📌 Press X to toggle | Press Q to manual swing")
print("🎯 Chases targets even through Anti-Bat velocity tricks!")
print("📊 Prediction: " .. State.predictionTime .. "s | Speed: " .. State.chaseSpeed)

-- Cleanup on unload
task.spawn(function()
    while wait(1) do
        if not game:IsLoaded() then
            stopAimbot()
            break
        end
    end
end)
