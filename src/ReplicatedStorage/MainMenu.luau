local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local signal = RS:WaitForChild("GallerySignal")
local R = require(RS:WaitForChild("Rules"))
local hall = workspace:WaitForChild("Museum")
local face = hall:WaitForChild("Statue"):WaitForChild("Face")
local Menu = {}
local lobby
local mode = R.Coop and "Co-op" or "Solo"
local difficulty, double = R.Difficulty, R.Double
local shuffle = R.Shuffle == true
local savedFov
local rgb = Color3.fromRGB
local ink, paper = rgb(15, 18, 22), rgb(246, 239, 221)
local gold, muted = rgb(238, 198, 136), rgb(190, 191, 189)
local dark = rgb(37, 41, 46)

local function make(class, parent, props)
    local obj = Instance.new(class)
    for key, value in pairs(props) do obj[key] = value end
    obj.Parent = parent
    return obj
end

local screen = make("ScreenGui", gui, {
    Name = "GalleryMenu", ResetOnSpawn = false, DisplayOrder = 25,
    IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local shade = make("Frame", screen, {
    Size = UDim2.fromScale(1, 1), BackgroundColor3 = ink, BorderSizePixel = 0,
})
local panel = make("Frame", shade, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(404, 528), BackgroundColor3 = ink,
    BackgroundTransparency = 0.035, BorderSizePixel = 0,
})
make("UICorner", panel, {CornerRadius = UDim.new(0, 20)})
make("UIStroke", panel, {Color = gold, Transparency = 0.77})
local scale = make("UIScale", panel, {Scale = 1})
local function line(y, height, text, size, font, colour)
    return make("TextLabel", panel, {
        Position = UDim2.fromOffset(28, y), Size = UDim2.fromOffset(348, height),
        BackgroundTransparency = 1, Text = text, TextColor3 = colour,
        TextSize = size, Font = font, TextWrapped = true,
    })
end

local function button(name, text, x, y, width, height)
    local b = make("TextButton", panel, {
        Name = name, Text = text, TextSize = 15, Font = Enum.Font.GothamMedium,
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height),
        BorderSizePixel = 0, BackgroundColor3 = dark, TextColor3 = paper,
        AutoButtonColor = true,
    })
    make("UICorner", b, {CornerRadius = UDim.new(0, 10)})
    return b
end

line(12, 74, "Still Life", 72, Enum.Font.Garamond, paper)

local info = line(392, 42, "Connecting to the gallery…", 14, Enum.Font.Gotham, muted)
local primary = button("Start", "Please wait", 28, 445, 348, 46)
local decline = button("Decline", "Decline", 28, 493, 348, 27)
decline.BackgroundTransparency = 1
decline.Visible = false
local rows = {}

local function row(name, y, options)
    local heading = line(y, 18, name, 12, Enum.Font.GothamMedium, muted)
    heading.TextXAlignment = Enum.TextXAlignment.Left
    rows[name] = {}
    local width = (348 - 8 * (#options - 1)) / #options
    for i, text in ipairs(options) do
        local x = 28 + (i - 1) * (width + 8)
        rows[name][text] = button(text, text, x, y + 23, width, 40)
    end
end

row("MODE", 98, {"Solo", "Co-op"})
row("DIFFICULTY", 174, {"Gentle", "Normal", "Hard"})
row("STATUES", 250, {"One", "Two"})

-- The label and the switch share one click target.
local shuffleButton = button("RandomizePaintings", "Randomize paintings", 28, 320, 348, 40)
shuffleButton.BackgroundTransparency = 1
shuffleButton.Visible = false
shuffleButton.AutoButtonColor = false
shuffleButton.TextXAlignment = Enum.TextXAlignment.Left
local track = make("Frame", shuffleButton, {
    Name = "ShuffleTrack", Position = UDim2.fromOffset(300, 7),
    Size = UDim2.fromOffset(48, 26), BorderSizePixel = 0,
    BackgroundColor3 = rgb(70, 74, 80), Active = false,
})
make("UICorner", track, {CornerRadius = UDim.new(1, 0)})
local knob = make("Frame", track, {
    Name = "ShuffleKnob", Position = UDim2.fromOffset(3, 3),
    Size = UDim2.fromOffset(20, 20), BorderSizePixel = 0,
    BackgroundColor3 = paper, Active = false,
})
make("UICorner", knob, {CornerRadius = UDim.new(1, 0)})
local action
local function style(b, selected, enabled)
    b.Active = enabled
    b.Selectable = enabled
    b.AutoButtonColor = enabled
    b.BackgroundColor3 = selected and gold or dark
    b.TextColor3 = selected and ink or (enabled and paper or muted)
    b.TextTransparency = (selected or enabled) and 0 or 0.48
end

-- A separate line keeps the instructions and the play button clear.
local bestLine = line(362, 24, "", 14, Enum.Font.GothamMedium, gold)
bestLine.Name = "PersonalBest"
bestLine.TextScaled = true
bestLine.TextWrapped = false
make("UITextSizeConstraint", bestLine, {MinTextSize = 8, MaxTextSize = 14})
local wanted, requestAt = nil, 0
local function bestText(value)
    if type(value) == "number" then return R.pbTime(value) end
    if value == "empty" then return "No escape yet" end
    if value == "offline" then return "Unavailable" end
    if value == "saving" then return "Saving…" end
    return "Loading…"
end

local function showBest(s)
    bestLine.Visible = not s.busy and (s.host or s.offer ~= nil)
    if not bestLine.Visible then wanted = nil return end
    local key = R.pbMode(difficulty, double, mode == "Co-op")
    if wanted ~= key then
        wanted, requestAt = key, os.clock() + 0.18
    end
    local pb = s.pb
    if not pb or pb.mode ~= key then
        bestLine.Text = "Checking best time…"
        return
    end
    local label = pb.session and "Session best" or "Personal best"
    bestLine.Text = label .. "    " .. bestText(pb.best)
end

local function requestBest()
    if not lobby or not wanted or os.clock() < requestAt then return end
    local pb = lobby.pb
    if pb and pb.mode == wanted and pb.best ~= "offline" then return end
    requestAt = os.clock() + ((pb and pb.mode == wanted) and 30 or 0.7)
    signal:FireServer("pb", {
        version = lobby.version, mode = mode, difficulty = difficulty, double = double,
    })
end

local function paint()
    local s = lobby
    if not s then return end
    showBest(s)
    local edit = s.host and not s.busy and not s.offer
    local showChoices = not s.busy and (s.host or s.offer ~= nil)
    shuffleButton.Visible = showChoices
    shuffleButton.Active = edit
    shuffleButton.Selectable = edit
    shuffleButton.TextColor3 = edit and paper or muted
    track.BackgroundColor3 = shuffle and gold or rgb(70, 74, 80)
    knob.BackgroundColor3 = shuffle and ink or paper
    knob.Position = UDim2.fromOffset(shuffle and 25 or 3, 3)
    local selected = {
        MODE = mode, DIFFICULTY = difficulty, STATUES = double and "Two" or "One",
    }
    for name, group in pairs(rows) do
        for text, b in pairs(group) do
            local available = (text ~= "Solo" or s.count == 1)
                and (text ~= "Two" or s.available)
            style(b, showChoices and text == selected[name], edit and available)
        end
    end

    action = nil
    decline.Visible = s.offer ~= nil and not s.host and not s.busy
    if s.busy then
        info.Text = "A solo shift is in progress. Wait for the player to return to the menu."
        primary.Text = "Gallery in use"
    elseif not s.ready then
        info.Text, primary.Text = "Preparing the gallery…", "Please wait"
    elseif s.offer and s.host then
        info.Text = s.count == 1 and "Waiting for a partner in this server."
            or "Waiting for your partner to accept."
        action, primary.Text = "cancel", "Cancel invitation"
    elseif s.offer then
        info.Text = "Your host chose the settings above. Join this shift?"
        action, primary.Text = "accept", "Join game"
    elseif not s.host then
        info.Text, primary.Text = "The host is choosing your settings.", "Waiting for host"
    else
        action = "start"
        primary.Text = mode == "Solo" and "Start game"
            or (s.count == 1 and "Wait for partner" or "Invite partner")
        info.Text = s.count == 2 and "Two players here. Both must watch the statue."
            or (mode == "Co-op" and "Your partner needs to join this server."
            or "Scan three portraits. Watch the statue when it gets close.")
        if not s.available then info.Text = "Second statue unavailable. One statue ready." end
    end
    style(primary, action ~= nil, action ~= nil)
end
local function canClick()
    return screen.Enabled and lobby and not gui:FindFirstChild("GalleryOpening")
end

shuffleButton.Activated:Connect(function()
    if not canClick() or not lobby.host or lobby.busy or lobby.offer then return end
    shuffle = not shuffle
    paint()
end)

local function connectChoice(name, text, b)
    b.Activated:Connect(function()
        if not canClick() or not b.Active or not lobby.host then return end
        if lobby.busy or lobby.offer then return end
        if name == "MODE" then mode = text
        elseif name == "DIFFICULTY" then difficulty = text
        else double = text == "Two" end
        paint()
    end)
end

for name, group in pairs(rows) do
    for text, b in pairs(group) do connectChoice(name, text, b) end
end

primary.Activated:Connect(function()
    if not canClick() or not action then return end
    signal:FireServer(action, {
        shuffle = shuffle,
        version = lobby.version, mode = mode, difficulty = difficulty, double = double,
    })
end)

decline.Activated:Connect(function()
    if canClick() and decline.Visible then
        signal:FireServer("cancel", {version = lobby.version})
    end
end)
function Menu.show(s)
    local changed = not lobby or lobby.version ~= s.version
        or lobby.ready ~= s.ready or lobby.busy ~= s.busy
    lobby = s
    if not screen.Enabled then
        savedFov = nil
        screen.Enabled = true
    end
    if not changed then showBest(s) return end
    if s.offer then
        mode, difficulty, double = "Co-op", s.offer.difficulty, s.offer.double
        shuffle = s.offer.shuffle == true
    elseif s.count == 2 then
        mode = "Co-op"
    end
    if not s.available then double = false end
    paint()
end

function Menu.isOpen()
    return screen.Enabled
end
function Menu.render(cam)
    requestBest()
    local view = cam.ViewportSize
    local width, height = math.max(1, view.X), math.max(1, view.Y)
    local wide = width / height >= 1.35 and width >= 540
    local busy = not lobby or lobby.busy
    local size = math.min(1.16, (height - 82) / 528, (width - 32) / 404)
    scale.Scale = math.max(0.1, size)
    panel.Position = UDim2.fromScale(wide and not busy and 0.28 or 0.5, 0.52)
    shade.BackgroundTransparency = busy and 0 or (wide and 0.78 or 0.30)

    if not savedFov then savedFov = cam.FieldOfView end
    if not cam.CameraSubject and player.Character then
        local hum = player.Character:FindFirstChildOfClass("Humanoid")
        if hum then cam.CameraSubject = hum end
    end
    player.CameraMode = Enum.CameraMode.Classic
    Input.MouseIconEnabled = true
    Input.MouseBehavior = Enum.MouseBehavior.Default
    cam.CameraType = Enum.CameraType.Scriptable
    cam.FieldOfView = 43
    local focus = face.Position + Vector3.new(0, -0.95, 0)
    local shift = wide and math.min(6, 1.95 * width / height) or 0
    local eye = focus + Vector3.new(shift, 0.28, -5.8)
    local target = focus + Vector3.new(shift, 0, 0)
    cam.CFrame = CFrame.lookAt(eye, target)
    cam.Focus = CFrame.new(target)
end

function Menu.close()
    if not screen.Enabled then return end
    screen.Enabled = false
    lobby, action = nil, nil
    wanted = nil
    local cam = workspace.CurrentCamera
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if cam then
        cam.FieldOfView = savedFov or 70
        if hum then cam.CameraSubject = hum end
        cam.CameraType = Enum.CameraType.Custom
    end
    savedFov = nil
    player.CameraMode = Enum.CameraMode.LockFirstPerson
    Input.MouseIconEnabled = false
end

return Menu
