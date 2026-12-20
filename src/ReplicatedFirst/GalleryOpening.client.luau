local SETTLE_SECONDS = 2.4
local FADE_SECONDS = 0.50
local TIMEOUT_SECONDS = 15

local First = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Actions = game:GetService("ContextActionService")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui", TIMEOUT_SECONDS)
if not gui then return end

local screen = Instance.new("ScreenGui")
screen.Name = "GalleryOpening"
screen.DisplayOrder = 100
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.ScreenInsets = Enum.ScreenInsets.None
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local shade = Instance.new("Frame")
shade.Name = "Backdrop"
shade.Size = UDim2.fromScale(1, 1)
shade.BorderSizePixel = 0
shade.BackgroundColor3 = Color3.fromRGB(12, 15, 18)
shade.Parent = screen

local function label(name, text, offset, size, font, color)
    local line = Instance.new("TextLabel")
    line.Name = name
    line.Text = text
    line.Font = font
    line.TextSize = size
    line.TextColor3 = color
    line.TextTransparency = 1
    line.BackgroundTransparency = 1
    line.AnchorPoint = Vector2.new(0.5, 0.5)
    line.Position = UDim2.new(0.5, 0, 0.5, offset)
    line.Size = UDim2.new(1, 0, 0, size + 12)
    line.Parent = shade
    return line
end

local title = label("Title", "Still Life", 0, 48, Enum.Font.Garamond, Color3.fromRGB(247, 240, 218))
screen.Parent = gui

local action = "StillLifeOpeningInput"
local closed = false
local connection

local function close()
    if closed then return end
    closed = true
    if connection then connection:Disconnect() end
    Actions:UnbindAction(action)
    screen:Destroy()
end

task.delay(TIMEOUT_SECONDS, close)
Actions:BindActionAtPriority(action, function()
    return Enum.ContextActionResult.Sink
end, false, 4000, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
    Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.E, Enum.KeyCode.Space)

First:RemoveDefaultLoadingScreen()

local function lampsPresent(hall)
    local overhead, pictures = 0, 0
    for _, fixture in ipairs(hall:GetChildren()) do
        if fixture.Name == "Skylight" and fixture:FindFirstChildOfClass("SurfaceLight") then
            overhead = overhead + 1
        elseif fixture.Name == "PictureLight" and fixture:FindFirstChildOfClass("PointLight") then
            pictures = pictures + 1
        end
    end
    return overhead >= 6 and pictures >= 3
end

local function ready()
    if not game:IsLoaded() then return false end
    local camera = workspace.CurrentCamera
    local character = player.Character
    if not camera or not camera.CameraSubject or not character or not character:FindFirstChild("Head") then
        return false
    end
    local hud = gui:FindFirstChild("StillLife")
    local hall = workspace:FindFirstChild("Museum")
    return hud and hud:FindFirstChild("Instruction") and hall and lampsPresent(hall)
end

local function smooth(t)
    local x = math.clamp(t, 0, 1)
    return x * x * (3 - 2 * x)
end

local start = os.clock()
local elapsed = 0
local activeCamera, activeCharacter
local showing = false
connection = Run.PreRender:Connect(function(dt)
    local film = gui:FindFirstChild("StillLifeFilm")
    if (film and film.Enabled) or player:GetAttribute("GalleryFull") then
        close()
        return
    end

    if not showing or activeCamera ~= workspace.CurrentCamera or activeCharacter ~= player.Character then
        showing = ready()
        activeCamera, activeCharacter = workspace.CurrentCamera, player.Character
        elapsed = 0
    elseif showing then
        elapsed = elapsed + math.min(dt, 0.1)
    end

    local age = os.clock() - start
    local alpha = smooth((elapsed - SETTLE_SECONDS) / FADE_SECONDS)
    local out = smooth((elapsed - SETTLE_SECONDS + 0.32) / 0.38)
    title.TextTransparency = math.max(1 - smooth(age / 0.35), out)
    shade.BackgroundTransparency = alpha
    if alpha >= 1 then close() end
end)
