-- Desktop player controller. The server decides whether a scan is valid.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Gui = game:GetService("GuiService")
local player = Players.LocalPlayer
local R = require(RS:WaitForChild("Rules"))
local signal = RS:WaitForChild("GallerySignal")
local hall = workspace:WaitForChild("Museum")
local art = {hall:WaitForChild("Canvas1"), hall:WaitForChild("Canvas2"), hall:WaitForChild("Canvas3")}
local door = hall:WaitForChild("Exit")
local gui = player:WaitForChild("PlayerGui")
local P = require(RS:WaitForChild("Portraits"))
local S = require(RS:WaitForChild("Soundscape"))
local F = require(RS:WaitForChild("CutsceneController"))
local Menu = require(RS:WaitForChild("MainMenu"))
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
-- One projected target and one text prompt. The centre dot stays on screen.
local screen = make("ScreenGui",gui,{Name="StillLife",IgnoreGuiInset=true,
    ResetOnSpawn=false,DisplayOrder=12,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local dot = rect(screen,.5,.5,0,0,paper,1)
dot.AnchorPoint = Vector2.new(.5,.5)
dot.Size = UDim2.fromOffset(5,5)
make("UIStroke",dot,{Thickness=1.4,Color=coal})
local badge = rect(screen,.5,.5,0,0,coal,1)
badge.Name = "Direction"
badge.AnchorPoint = Vector2.new(.5,.5)
badge.Size = UDim2.fromOffset(34,34)
badge.Visible = false
local ring = make("UIStroke",badge,{Color=paper,Thickness=2})
local icon = label(badge,0,-.025,1,1,"",18,paper,Enum.Font.GothamBold)
local prompt = rect(screen,.5,.85,0,0,rgb(12,15,18),.30)
prompt.Name = "Instruction"
prompt.BackgroundTransparency=.14
prompt.AnchorPoint=Vector2.new(.5,.5)
prompt.Size=UDim2.new(.92,0,0,44)
make("UISizeConstraint",prompt,{MaxSize=Vector2.new(418,48)})
local tip = label(prompt,.025,0,.95,1,"Entering the gallery…",17,paper,Enum.Font.GothamMedium)
local track=rect(prompt,.115,.9,.77,.065,rgb(71,73,78))
track.Visible=false
local fill=rect(track,0,0,0,1,gold)

local hint = rect(screen, 0.5, 0, 0, 0, rgb(12, 15, 18), 0.21)
hint.Name = "StatueHint"
hint.AnchorPoint = Vector2.new(0.5, 0)
hint.Size = UDim2.fromOffset(432, 72)
hint.BackgroundTransparency = 0.16
hint.Visible = false
local hintScale = make("UIScale", hint, {Scale = 1})

label(hint, 0, 0.10, 1, 0.43,
    "It moves when you're not looking", 22, paper, Enum.Font.GothamMedium)
label(hint, 0, 0.53, 1, 0.33,
    "Stare at it when it's close", 16, gold, Enum.Font.Gotham)

local names={"The Architect","The Curator","Untitled"}
local function goalName(s) return names[s.next] or "Exit" end
local function targetPart(s)
    if s.near then
        local a=hall:FindFirstChild(s.threat==2 and "Echo" or "Statue")
        if a then return a:FindFirstChild("Face") end
    end
    return art[s.next] or door
end
local latest,held,nextSend,progress,goal=nil,false,0,0,0
local lastRound,mode,lastStep=0,"",0
local faceFront=false
local lamps={}
for _,v in ipairs(hall:GetDescendants()) do
    if (v:IsA("PointLight") or v:IsA("SurfaceLight")) and
        (v.Parent.Name=="PictureLight" or v.Parent.Name=="Skylight") then
        table.insert(lamps,{v,v.Brightness})
    end
end
local function relight(n)
    for _,l in ipairs(lamps) do l[1].Brightness=l[2]*n end
end
local function show(s)
    if s.round~=lastRound then
        F.reset()
        relight(1)
        P.reset()
        S.quiet()
        faceFront=true
        mode=""
        lastRound, held, progress, goal, latest = s.round, false, 0, 0, nil
        screen.Enabled=true
        badge.Visible=false
    end
    local before=latest
    latest=s
    if s.phase~="Playing" then
        if not before or before.phase=="Playing" then
            held=false
            screen.Enabled=false
            relight(1)
            F.start(s)
        end
        return
    end
    if not before or s.next~=before.next then
        P.select(s.next)
    end
    S.moving(1,s.dragA)
    S.moving(2,s.dragB)
    local tag,value="",0
    if s.hold>0 then tag,value="Stare",s.hold
    elseif s.aim and not s.near then tag,value="Scan",s.ratio end
    if tag~=mode then progress=value end
    mode,goal=tag,value
    track.Visible=tag~=""
end
-- Guide the player towards the actual 3D point. Mirroring a behind-camera
-- projection would point to the wrong side, so use camera-local X for turns.
local function guide(cam,s)
    local target=targetPart(s)
    if not target then badge.Visible=false return end
    local point=target.Position
    local exit=s.next==0
    if exit then point=Vector3.new(point.X,5.3,point.Z) end
    local view=cam.ViewportSize
    local width,height=math.max(1,view.X),math.max(1,view.Y)
    local pt,visible=cam:WorldToViewportPoint(point)
    local localPos=cam.CFrame:PointToObjectSpace(point)
    local dx,dy=pt.X-width/2,pt.Y-height/2
    local behind=localPos.Z>=0
    local marginX,marginY=math.max(1,width*.5-42),math.max(1,height*.5-84)
    local inView=visible and not behind and math.abs(dx)<marginX and math.abs(dy)<marginY
    local direction
    if not inView then
        if behind then
            dx,dy=localPos.X>=0 and 1 or -1,0
        end
        local scale=math.max(math.abs(dx)/marginX,math.abs(dy)/marginY,.00001)
        dx,dy=dx/scale,dy/scale
        if math.abs(dx)/marginX>=math.abs(dy)/marginY then
            direction=dx>0 and "Turn right" or "Turn left"
        else direction=dy>0 and "Look down" or "Look up" end
    end
    local watched=s.hold>0
    local ready=s.aim and not s.near
    badge.Visible=not (ready or watched)
    local col=s.near and alert or paper
    ring.Color=col
    icon.TextColor3=col
    if inView then
        -- Leave the precise aim point clear when it is already under the reticle.
        local centered=dx*dx+dy*dy<30*30
        if centered then dy=dy-43 end
        icon.Text=s.near and "!" or (exit and "GO" or tostring(s.done+1))
        icon.Rotation=0
    else
        icon.Text=">"
        icon.Rotation=math.deg(math.atan2(dy,dx))
    end
    local top = width < 940 and 62 or 16
    local scale = math.clamp(math.min((width - 28) / 432, (height / 2 - top - 44) / 72), 0.1, 1)
    hintScale.Scale = scale
    hint.Position = UDim2.new(0.5, 0, 0, top)
    hint.Visible = true

    local badgeY = height / 2 + dy
    if math.abs(dx) < 216 * scale + 22 then
        badgeY = math.max(badgeY, top + 72 * scale + 22)
    end
    badge.Position = UDim2.fromOffset(width / 2 + dx, badgeY)
    local msg
    if watched then
        msg="Keep looking   /   Hold its gaze"
    elseif s.near then
        msg=(direction or "Look at the statue") .. (s.duo and "   /   Both watch!" or "   /   Hold its gaze!")
    elseif exit then
        msg=(direction or (s.duo and "Meet at the doors" or "Walk to the doors")).."   /   EXIT"
    elseif ready then
        msg=(held and "Scanning" or "Hold E to scan") .. "   /   " .. goalName(s)
    elseif direction then
        msg=direction.."   /   "..goalName(s)
    else
        local distance=(point-cam.CFrame.Position).Magnitude
        if distance>R.Reach then
            msg="Move closer   /   "..goalName(s).."   /   Hold E"
        else
            msg="Aim at the marker   /   Hold E to scan"
        end
    end
    tip.Text,tip.TextColor3=msg,ready and gold or col
    local focus=ready or watched
    prompt.Position=UDim2.fromScale(.5,focus and .68 or .85)
    local pulse=os.clock()-lastStep<.15
    dot.Size=UDim2.fromOffset(pulse and 8 or 5,pulse and 8 or 5)
    dot.BackgroundColor3=(pulse or s.near) and alert or (ready and gold or paper)
end
F.init(gui)
S.init()
screen.Enabled = false
local confirmUntil, noticeUntil = 0, 0

local function showMenu(data)
    if not Menu.isOpen() then
        F.reset()
        S.quiet()
        P.reset()
        P.select(-1)
        relight(1)
    end
    held, latest, faceFront = false, nil, false
    confirmUntil, noticeUntil = 0, 0
    screen.Enabled = false
    Menu.show(data)
end

signal.OnClientEvent:Connect(function(kind, a, b)
    if kind == "lobby" then
        showMenu(a)
    elseif kind == "frame" then
        if a.round ~= lastRound then
            confirmUntil, noticeUntil = 0, 0
        end
        if a.waiting and (not latest or not latest.waiting or a.round ~= lastRound) then
            noticeUntil = os.clock() + 4
        end
        Menu.close()
        show(a)
    elseif kind == "cue" and not Menu.isOpen() then
        if a == "Step" then lastStep = os.clock() else S.cue(a) end
    end
end)
Input.InputBegan:Connect(function(key, processed)
    if processed or Menu.isOpen() or not latest then return end
    if Input:GetFocusedTextBox() then return end

    if key.KeyCode == Enum.KeyCode.M then
        if latest.phase == "Playing" then
            local now = os.clock()
            if now >= confirmUntil then
                confirmUntil = now + 2
                return
            end
            confirmUntil = 0
        elseif not F.ready() then
            return
        end
        held = false
        signal:FireServer("menu", latest.round)
        return
    end

    if key.KeyCode ~= Enum.KeyCode.E then return end
    if latest.phase == "Playing" then
        held = true
    elseif F.ready() then
        signal:FireServer("retry", latest.round)
    end
end)

Input.InputEnded:Connect(function(key)
    if key.KeyCode == Enum.KeyCode.E then held = false end
end)
Input.WindowFocusReleased:Connect(function() held = false end)
Gui.MenuOpened:Connect(function() held = false end)
Run:BindToRenderStep("StillLifePresentation", Enum.RenderPriority.Camera.Value + 1, function(dt)
    local cam, now = workspace.CurrentCamera, os.clock()
    if not cam then return end
    if player:GetAttribute("GalleryFull") then
        Menu.close()
        screen.Enabled = true
        tip.Text = "This gallery is full. Join a different server."
        return
    end
    if Menu.isOpen() then
        Menu.render(cam)
        return
    end
    if not latest then return end
    if latest.phase ~= "Playing" then
        F.render(latest)
        return
    end
    if faceFront then
        local pos = cam.CFrame.Position
        cam.CFrame = CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1))
        faceFront = false
    end
    if now >= nextSend then
        signal:FireServer("aim", cam.CFrame.LookVector, held and not Input:GetFocusedTextBox())
        nextSend = now + 0.055
    end
    guide(cam, latest)
    if now < confirmUntil then
        tip.Text = latest.duo and "Press M again to end the shift for both players"
            or "Press M again to return to the menu"
    elseif latest.waiting and now < noticeUntil and not latest.near then
        tip.Text = "A partner is waiting. Press M twice for the menu."
    end
    S.update(dt, now)
    progress = progress + (goal - progress) * (1 - math.exp(-20 * dt))
    fill.Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1)
    local dim = latest.done == 2 and (0.80 + 0.14 * math.sin(2.1 * now)) or 1
    relight(dim)
end)
