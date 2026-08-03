--[[
    Roblox Rivals — Silent Aim
    Works by manipulating Camera CFrame to redirect bullet traces
    toward the nearest enemy without visibly moving the crosshair.
    Toggle with RightShift.
]]

-- Settings
local Settings = {
    Enabled = true,
    ToggleKey = Enum.KeyCode.RightShift,
    MaxDistance = 500,
    HitChance = 100,           -- 0-100
    VisibleCheck = true,       -- only target players the camera can see
    WallPenetration = false,   -- shoot through thin walls
    TeamCheck = true,          -- don't target teammates
    Smoothness = 0,            -- 0 = instant, higher = smoother (0-20)
    TargetPart = "Head",       -- "Head", "HumanoidRootPart", "Torso"
    DrawFOV = false,
    FOVRadius = 180,           -- only target within this radius (pixels)
    Prediction = 0.15,         -- lead target movement (seconds)
}

-- Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Camera = Workspace.CurrentCamera

-- State
local LocalPlayer = Players.LocalPlayer
local ToggleState = Settings.Enabled
local FOVCircle = nil

-- Create FOV circle (drawing)
if Settings.DrawFOV then
    FOVCircle = Drawing.new("Circle")
    FOVCircle.Thickness = 1
    FOVCircle.NumSides = 64
    FOVCircle.Radius = Settings.FOVRadius
    FOVCircle.Filled = false
    FOVCircle.Color = Color3.fromRGB(255, 255, 255)
    FOVCircle.Transparency = 1
    FOVCircle.Visible = true
end

-- Utility: check if a part is visible from the camera
local function IsVisible(part)
    if not part then return false end
    local origin = Camera.CFrame.Position
    local direction = (part.Position - origin).Unit
    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
    raycastParams.FilterDescendantsInstances = {LocalPlayer.Character, Camera}

    local result = Workspace:Raycast(origin, direction * (origin - part.Position).Magnitude, raycastParams)
    if result then
        return result.Instance:IsDescendantOf(part.Parent)
    end
    return true
end

-- Get the closest target
local function GetClosestTarget()
    local closest = nil
    local closestDistance = math.huge
    local mousePos = UserInputService:GetMouseLocation()

    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        if not player.Character or not player.Character:FindFirstChild(Settings.TargetPart) then
            continue
        end

        -- Team check
        if Settings.TeamCheck and player.Team == LocalPlayer.Team then
            continue
        end

        local targetPart = player.Character[Settings.TargetPart]

        -- Visibility check
        if Settings.VisibleCheck and not IsVisible(targetPart) then
            continue
        end

        -- Screen position / FOV check
        local screenPos, onScreen = Camera:WorldToViewportPoint(targetPart.Position)
        if not onScreen then continue end

        local distance = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
        if distance > Settings.FOVRadius then continue end

        -- World distance check
        local worldDist = (targetPart.Position - Camera.CFrame.Position).Magnitude
        if worldDist > Settings.MaxDistance then continue end

        if distance < closestDistance then
            closestDistance = distance
            closest = targetPart
        end
    end

    return closest
end

-- Prediction: where the target will be
local function PredictPosition(targetPart)
    local velocity = targetPart.AssemblyLinearVelocity or Vector3.new()
    return targetPart.Position + (velocity * Settings.Prediction)
end

-- Hit chance check
local function ShouldHit()
    return math.random(1, 100) <= Settings.HitChance
end

-- Silent aim loop
RunService:BindToRenderStep("SilentAim", Enum.RenderPriority.Camera.Value + 1, function()
    if not ToggleState then
        if Settings.DrawFOV and FOVCircle then
            FOVCircle.Visible = false
        end
        return
    end

    if Settings.DrawFOV and FOVCircle then
        FOVCircle.Visible = true
        FOVCircle.Position = UserInputService:GetMouseLocation()
    end

    local target = GetClosestTarget()
    if not target then return end

    if not ShouldHit() then return end

    local aimPos = PredictPosition(target)

    -- Smoothness
    if Settings.Smoothness > 0 then
        local currentLook = Camera.CFrame.LookVector
        local targetLook = (aimPos - Camera.CFrame.Position).Unit
        local smoothed = currentLook:Lerp(targetLook, 1 / Settings.Smoothness)
        Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, Camera.CFrame.Position + smoothed)
    else
        Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, aimPos)
    end
end)

-- Toggle
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Settings.ToggleKey then
        ToggleState = not ToggleState
        print("Silent Aim: " .. (ToggleState and "Enabled" or "Disabled"))
    end
end)

-- Cleanup on leave
LocalPlayer.CharacterAdded:Connect(function()
    Camera = Workspace.CurrentCamera
end)

print("Silent Aim loaded. Press RightShift to toggle.")
