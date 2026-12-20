-- The player remains anonymous until the camera returns to the third canvas.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local hall = workspace:WaitForChild("Museum")
local art = {hall:WaitForChild("Canvas1"), hall:WaitForChild("Canvas2"), hall:WaitForChild("Canvas3")}
local door = hall:WaitForChild("Exit")
local P = {}
local function make(kind, parent, props)
    local obj = Instance.new(kind)
    for k, v in pairs(props) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local paper, coal = rgb(247, 240, 218), rgb(25, 28, 31)
local gold, alert = rgb(249, 206, 134), rgb(255, 188, 148)
local function rect(parent, x, y, w, h, color, round)
    local box = make("Frame", parent, {
        Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h),
        BackgroundColor3 = color, BorderSizePixel = 0,
    })
    if round then make("UICorner", box, {CornerRadius = UDim.new(round, 0)}) end
    return box
end
local function label(parent, x, y, w, h, text, size, color, font)
    return make("TextLabel", parent, {
        Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h),
        BackgroundTransparency = 1, Text = text, Font = font or Enum.Font.Gotham,
        TextSize = size, TextWrapped = true, TextColor3 = color or paper,
    })
end
local function sign(part, face, width, height)
    return make("SurfaceGui", gui, {
        Adornee = part, ResetOnSpawn = false,
        Name = "Inscription", Face = face, CanvasSize = Vector2.new(width, height),
        SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, LightInfluence = 0, Brightness = 1,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        AlwaysOnTop = false, ClipsDescendants = true,
    })
end
local info = {
    {"THE ARCHITECT", "1987  —  1994", rgb(124, 70, 52), rgb(217, 153, 109)},
    {"THE CURATOR", "1994  —  2003", rgb(57, 84, 91), rgb(162, 193, 179)},
    {"UNTITLED", "ACQUISITION PENDING", rgb(56, 51, 53), rgb(206, 177, 136)},
}
-- The caption and border share one active target. The prompt also gives a position.
local markerGold = rgb(255, 193, 65)
-- Set a StringValue in Explorer or drop a Decal onto the matching canvas.
local slots = script.Parent:WaitForChild("PaintingImages")
local slotNames = {"01_Front","02_Left"}
local function pictureId(index,canvas)
    local supplied = slots:WaitForChild(slotNames[index]).Value
    local decalId = ""
    for _,child in ipairs(canvas:GetChildren()) do
        if child:IsA("Decal") then
            if decalId == "" then decalId = child.Texture end
            child.Transparency = 1
        end
    end
    if supplied:match("^%s*$") then supplied = decalId end
    local digits = supplied:match("^%s*(%d+)%s*$") or supplied:match("rbxassetid://(%d+)")
        or supplied:match("[?&]id=(%d+)") or supplied:match("/asset/(%d+)")
    return digits and "rbxassetid://" .. digits or ""
end
local portraits = {}
for i, canvas in ipairs(art) do
    local data = info[i]
    local base = sign(canvas, Enum.NormalId.Back, 600, 800)
    local field = rect(base, 0, 0, 1, 1, data[3])
    if i < 3 then
    local shift = ({-0.06, 0.065, 0})[i]
    rect(field, 0.16 + shift, 0.09, 0.68, 0.51, data[4], 1)
    rect(field, 0.11, 0.52, 0.78, 0.42, coal, 1)
    rect(field, 0.4 + shift, 0.36, 0.2, 0.25, coal)
    rect(field, 0.314 + shift, 0.18, 0.372, 0.35, coal, 1)
    rect(field, 0.32 + shift, 0.326, 0.36, 0.0028, data[4])
    rect(field, 0.497, 0.565, 0.006, 0.25, data[4])
    end
    local picture
    if i < 3 then
        picture = make("ImageLabel",field,{
        Name="YourImage", BackgroundTransparency=1, Size=UDim2.fromScale(1,0.785),
        Image=pictureId(i,canvas), ScaleType=Enum.ScaleType.Crop,
    })
    end
    local plate = rect(field, 0, 0.785, 1, 0.215, coal)
    local title = label(plate, 0.025, 0.07, 0.95, 0.48, data[1], 48, paper, Enum.Font.Garamond)
    local caption = label(plate, 0.025, 0.56, 0.95, 0.36, data[2], 25, paper)
    label(field, 0.05, 0.044, 0.1, 0.05, "0" .. i, 21, paper)
    local imageBox
    if i == 3 then
        imageBox = rect(field, 0, 0, 1, 0.785, rgb(54, 52, 53))
        imageBox.ClipsDescendants = true
        rect(imageBox,.11,.065,.78,.745,rgb(154,129,101),1)
        rect(imageBox,.18,.60,.64,.68,rgb(52,45,44),1)
        rect(imageBox,.33,.24,.34,.46,rgb(64,54,50),1)
    end
    -- A single gold frame remains visible at a distance. No line on pale paper.
    local edge = rect(field, 0, 0, 1, 1, markerGold)
    edge.Name = "ActiveFrame"
    edge.BackgroundTransparency = 1
    edge.Visible = false
    edge.ZIndex = 2
    rect(edge, 0, 0, 1, 0.03, markerGold)
    rect(edge, 0, 0.03, 0.04, 0.755, markerGold)
    rect(edge, 0.96, 0.03, 0.04, 0.755, markerGold)
    portraits[i] = {picture = picture, edge = edge, plate = plate, title = title, caption = caption,
        imageBox = imageBox}
end

local plaque = sign(door, Enum.NormalId.Front, 1200, 220)
local doorText = label(plaque, 0, 0, 1, 1, "EXIT", 88, paper)
local front = sign(hall:WaitForChild("TitlePanel"), Enum.NormalId.Back, 1600, 200)
label(front, 0, 0, 1, 1, "S T I L L    L I F E      /      N I G H T    C O L L E C T I O N", 42, coal)
local last = portraits[3]
-- No scene-wide blur. Sample only the third portrait at small radial offsets.
local box = last.imageBox
local soft = rect(box,0,0,1,1,coal)
soft.BackgroundTransparency = 1
soft.Name = "Frosted"
local sharp = rect(box,0,0,1,1,coal)
sharp.BackgroundTransparency = 1
sharp.Name = "InFocus"
local generation, sitter, focus = 0, nil, 0
local quality = 0
local samples = {}
local glass = rect(box,0,0,1,1,rgb(70,65,72))
glass.BackgroundTransparency = .66
local function bust(character, target)
    local head = character and character:FindFirstChild("Head")
    if not head then return false end
    local world = make("WorldModel",target,{Name="Sitter"})
    for _,part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 1 then
            local allowed = part.Archivable
            part.Archivable = true
            local copy = part:Clone()
            part.Archivable = allowed
            if copy then
                for _,child in ipairs(copy:GetDescendants()) do
                    if child:IsA("LuaSourceContainer") or child:IsA("JointInstance")
                        or child:IsA("Constraint") or child:IsA("Sound") then child:Destroy() end
                end
                copy.Anchored, copy.LocalTransparencyModifier = true, 0
                copy.Parent = world
            end
        end
    end
    local size = math.clamp(head.Size.Y, 0.8, 2)
    local point = head.Position - Vector3.new(0,0.45*size,0)
    local vector = head.CFrame.LookVector
    local face = Vector3.new(vector.X,0,vector.Z)
    if face.Magnitude < 0.001 then face = Vector3.new(0,0,-1) end
    local cam = make("Camera",target,{FieldOfView=36,
        CFrame=CFrame.lookAt(point + face.Unit * (5*size),point)})
    target.CurrentCamera = cam
    return #world:GetChildren()>0
end
-- Focus moves the samples together, then dissolves into the sharp original.
local function position(o,x,y)
    o.Position = UDim2.fromScale(.015 + x,.082 + y)
end
local function paint(alpha)
    focus = math.clamp(alpha,0,1)
    soft.Visible = focus < 1
    sharp.Visible = focus > 0
    glass.BackgroundTransparency = .66 + .34 * focus
    for _,sample in ipairs(samples) do
        local spread = 1 - focus
        position(sample.node, sample.x*spread, sample.y*spread)
        sample.node.ImageTransparency = 1 - sample.weight * (sample.main and focus or spread)
    end
end
local function addSample(main,x,y,weight,asset,template)
    local layer
    if template then
        layer = template:Clone()
        layer.CurrentCamera = layer:FindFirstChildOfClass("Camera")
        layer.Parent = main and sharp or soft
    else
        layer = make("ImageLabel",main and sharp or soft,{
            BackgroundTransparency=1,Image=asset,ImageColor3=rgb(243,221,192),
        })
    end
    layer.Size=UDim2.fromScale(.97,.927)
    layer.ImageTransparency=1
    position(layer,x,y)
    table.insert(samples,{node=layer,x=x,y=y,weight=weight,main=main})
end
local function install(asset,template,count)
    samples={}
    soft:ClearAllChildren()
    sharp:ClearAllChildren()
    addSample(true,0,0,1,asset,template)
    -- A low-discrepancy disc avoids a visible horizontal or vertical double edge.
    for i=1,count do
        local a=2.39996323*i
        local radius=.16*math.sqrt((count-i+.5)/count)
        local x,y=math.cos(a)*radius,math.sin(a)*radius*.955
        addSample(false,x,y,1/(i+.68),asset,template)
    end
    paint(focus)
end
local function prepare(person)
    generation=generation+1
    quality=0
    local ticket=generation
    sitter=person
    samples={}
    soft:ClearAllChildren()
    sharp:ClearAllChildren()
    paint(0)
    task.spawn(function()
        -- Static 3D study for local tests, guests and missing user thumbnails.
        local character=person.Character
        if not character or not character:FindFirstChild("Head") then
            for attempt=1,25 do
                task.wait(.08)
                if generation~=ticket then return end
                character=person.Character
                if character and character:FindFirstChild("Head") then break end
            end
        end
        local template=make("ViewportFrame",nil,{
            Name="PortraitStudy",BackgroundTransparency=1,
            Ambient=rgb(173,163,153),LightColor=rgb(255,235,199),
            LightDirection=Vector3.new(-1,-.6,-1),
        })
        local ok,built=pcall(bust,character,template)
        if ticket==generation and ok and built and quality==0 then install(nil,template,9) end
        template:Destroy()
    end)
    task.spawn(function()
        if person.UserId<=0 then return end
        for attempt=1,3 do
            local ok,url,ready=pcall(function()
                return Players:GetUserThumbnailAsync(person.UserId,
                    Enum.ThumbnailType.AvatarBust,Enum.ThumbnailSize.Size420x420)
            end)
            if generation~=ticket then return end
            if ok and ready and url~="" then
                local image=make("ImageLabel",box,{BackgroundTransparency=1,Image=url,
                    ImageTransparency=1,Size=UDim2.fromOffset(1,1)})
                for _=1,50 do
                    if image.IsLoaded or generation~=ticket then break end
                    task.wait(.1)
                end
                local loaded=image.IsLoaded
                image:Destroy()
                if ticket~=generation then return end
                if loaded then
                    -- Don't swap the sitter midway through the final shot.
                    if focus==0 then quality=1 install(url,nil,49) end
                    return
                end
            end
            task.wait(1)
        end
    end)
end
function P.reveal(victimId)
    local person = victimId and Players:GetPlayerByUserId(victimId) or player
    if person~=sitter then prepare(person) end
    last.title.Text = "THE ARCHIVIST"
    last.caption.Text = person.DisplayName .. "    /    2026  —  2026"
    last.caption.TextScaled = true
    last.plate.BackgroundColor3 = paper
    last.title.TextColor3,last.caption.TextColor3=coal,coal
    paint(0)
end
function P.focus(amount)
    if amount~=focus then paint(amount) end
end
function P.reset()
    prepare(player)
    last.title.Text,last.caption.Text=info[3][1],info[3][2]
    last.caption.TextScaled=false
end
function P.select(n)
    for i,work in ipairs(portraits) do
        local active = i == n
        work.edge.Visible = active
        work.plate.BackgroundColor3 = active and markerGold or coal
        work.title.TextColor3 = active and coal or paper
        work.caption.TextColor3 = active and coal or paper
    end
    doorText.Text = n == 0 and "EXIT    /    UNLOCKED" or "EXIT"
    doorText.TextColor3 = n == 0 and markerGold or paper
end
return P
