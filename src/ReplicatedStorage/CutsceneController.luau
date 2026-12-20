-- A local sequence owns the camera only after a server-confirmed ending.
-- All times use a single clock. No delayed callbacks can leak into the next round.
local Players = game:GetService("Players")
local Tween = game:GetService("TweenService")
local R = require(script.Parent:WaitForChild("Rules"))
local S = require(script.Parent:WaitForChild("Soundscape"))
local P = require(script.Parent:WaitForChild("Portraits"))
local hall = workspace:WaitForChild("Museum")
local left, right = hall:WaitForChild("DoorA"), hall:WaitForChild("DoorB")
local closedA, closedB = left.CFrame, right.CFrame
local third = hall:WaitForChild("Canvas3")
local F = {}
local film, overlay, fade, caption, title, retry
local function new(class, parent, properties)
    local obj = Instance.new(class)
    for k,v in pairs(properties) do obj[k]=v end
    obj.Parent=parent
    return obj
end
local function words(y,height,font,size,color)
    return new("TextLabel",overlay,{BackgroundTransparency=1,Text="",TextWrapped=true,
        Size=UDim2.fromScale(.92,height),Position=UDim2.fromScale(.04,y),Font=font,
        TextSize=size,TextColor3=color,TextStrokeTransparency=.38,ZIndex=5})
end
local clockLine, recordLine
local function resultLabel(name, y, height, size, colour)
    local item = words(y,height,Enum.Font.GothamMedium,size,colour)
    item.Name = name
    item.TextScaled = true
    item.TextWrapped = false
    new("UITextSizeConstraint", item, {MinTextSize=6, MaxTextSize=size})
    return item
end

local function updateResult(f, s)
    if not s or s.round ~= f.round or f.kind ~= "Escaped" then return end
    local pb = s.pb
    if not pb or pb.status == f.lastPB then return end
    f.lastPB = pb.status
    clockLine.Text = "Escape time    " .. R.pbTime(pb.time)
    local record = pb.status == "record"
    recordLine.TextColor3 = record and Color3.fromRGB(245,197,118) or Color3.fromRGB(202,201,196)
    if pb.status == "saving" then
        recordLine.Text = "Saving personal best…"
    elseif pb.status == "failed" then
        recordLine.Text = "Save unconfirmed  /  Check the menu later"
    elseif record then
        recordLine.Text = (pb.session and "NEW SESSION BEST" or "NEW PERSONAL BEST")
            .. (pb.previous and ("    ·    Previous  " .. R.pbTime(pb.previous)) or "    ·    First escape")
    else
        recordLine.Text = (pb.session and "Session best    " or "Personal best    ") .. R.pbTime(pb.best)
    end
end

function F.init(gui)
    overlay=new("ScreenGui",gui,{Name="StillLifeFilm",DisplayOrder=40,IgnoreGuiInset=true,
        ResetOnSpawn=false,Enabled=false,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
    local ink = Color3.fromRGB(6,8,11)
    local paper = Color3.fromRGB(249,241,220)
    fade=new("Frame",overlay,{Size=UDim2.fromScale(1,1),BackgroundColor3=ink,
        BackgroundTransparency=1,BorderSizePixel=0,ZIndex=2})
    for _,y in ipairs({0,.94}) do
        new("Frame",overlay,{Position=UDim2.fromScale(0,y),Size=UDim2.fromScale(1,.06),
            BackgroundColor3=ink,BorderSizePixel=0,ZIndex=3})
    end
    title=words(.28,.18,Enum.Font.Garamond,44,paper)
    clockLine=resultLabel("EscapeTime",.48,.10,26,paper)
    recordLine=resultLabel("EscapeBest",.59,.075,16,paper)
    caption=words(.76,.15,Enum.Font.Gotham,18,paper)
    retry=words(.69,.12,Enum.Font.Gotham,16,Color3.fromRGB(245,197,118))
end
local function ease(t,start,duration)
    local a=math.clamp((t-start)/duration,0,1)
    return Tween:GetValue(a,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut)
end
local function doors(alpha)
    left.CFrame = closedA + Vector3.new(-4.42*alpha,0,0)
    right.CFrame = closedB + Vector3.new(4.42*alpha,0,0)
end
local function rememberParts(f,object)
    if not object then return end
    for _,p in ipairs(object:GetDescendants()) do
        if p:IsA("BasePart") then
            f.hidden[p]=p.LocalTransparencyModifier
            p.LocalTransparencyModifier=1
        end
    end
end
local function modelCopy(model)
    local copy = model:Clone()
    for _,p in ipairs(copy:GetDescendants()) do
        if p:IsA("Sound") or p:IsA("LuaSourceContainer") then p:Destroy()
        elseif p:IsA("BasePart") then
            p.LocalTransparencyModifier=0
            p.CanCollide=false
            p.Anchored=true
        end
    end
    copy.Name="MarbleDouble"
    copy.Parent=workspace
    return copy
end
function F.start(s)
    if film then return end
    local cam=workspace.CurrentCamera
    if not cam then return end
    S.quiet()
    P.select(s.phase=="Escaped" and 0 or -1)
    local f={victimId=s.victimId,round=s.round,kind=s.phase,start=os.clock(),hidden={},
        from=cam.CFrame,fov=cam.FieldOfView,focus=cam.Focus,mode=cam.CameraType}
    film=f
    cam.CameraType=Enum.CameraType.Scriptable
    for _,p in ipairs(Players:GetPlayers()) do rememberParts(f,p.Character) end
    overlay.Enabled=true
    title.Text,caption.Text,retry.Text="","",""
    clockLine.Text,recordLine.Text="",""
    clockLine.Visible,recordLine.Visible=false,false
    title.Position=UDim2.fromScale(.04,.28)
    caption.Position=UDim2.fromScale(.04,.76)
    fade.BackgroundTransparency=1
    if f.kind=="Caught" then
        local actual = (s.attacker==2 and hall:FindFirstChild("Echo")) or hall.Statue
        f.copy=modelCopy(actual)
        rememberParts(f,hall.Statue)
        rememberParts(f,hall:FindFirstChild("Echo"))
        local from=f.from.Position
        local d=actual:GetPivot().Position-from
        d=Vector3.new(d.X,0,d.Z)
        if d.Magnitude<0.05 then d=Vector3.new(0,0,-1) end
        f.axis=d.Unit
        -- The clone faces the player. Its head is 2.69 studs above its pivot.
        local glint=new("PointLight",f.copy.Face,{Color=Color3.fromRGB(255,196,142),
            Range=5,Brightness=1.1})
        f.glint=glint
    end
end
local function lost(f,cam,t)
    if t<0.62 then
        local p=f.from.Position
        local rush=math.clamp((t-.21)/.32,0,1)^2
        local dist=3.15-1.89*rush
        local foot=p+f.axis*dist-Vector3.new(0,2.69,0)
        local pose=CFrame.lookAt(foot,foot-f.axis)
        f.copy:PivotTo(pose)
        local gaze=CFrame.lookAt(p,f.copy.Face.Position)
        cam.CFrame=f.from:Lerp(gaze,ease(t,0,.23))*CFrame.Angles(0,0,math.rad(-3*rush))
        cam.FieldOfView=f.fov-12*rush
        if t>=.28 and not f.struck then
            f.struck=true
            f.copy.Seam.Material=Enum.Material.Neon
            f.copy.Seam.Color=Color3.fromRGB(251,169,83)
            S.cue("Impact")
        end
        return
    end
    if not f.revealed then
        f.revealed=true
        S.quiet()
        f.glint.Enabled=false
        f.copy:Destroy()
        f.copy=modelCopy(hall.Statue)
        local home=hall.PlinthStatue.Position
        f.copy:PivotTo(CFrame.new(home.X,3.25,home.Z))
        P.reveal(f.victimId)
    end
    -- Three seconds in darkness. Pull back from the eyes to the plaque, then the hall.
    fade.BackgroundTransparency=ease(t,3.62,.83)
    P.focus(ease(t,4.18,1.55))
    local away=ease(t,4.58,4.0)
    local pan=ease(t,8.65,3.35)
    local center=third.Position
    local point=center+Vector3.new(0,1.22*(1-away),0)
    local closePos=point-Vector3.new(2.6+10.9*away,0,0)
    local widePos=Vector3.new(0,7.25,20.8)
    local pos=closePos:Lerp(widePos,pan)
    local aim=point:Lerp(Vector3.new(0,5.35,-12),pan)
    local aspect=cam.ViewportSize.X/math.max(1,cam.ViewportSize.Y)
    local wide=math.clamp(math.deg(2*math.atan(1.39/math.max(.3,aspect))),63,110)
    cam.CFrame=CFrame.lookAt(pos,aim)
    cam.FieldOfView=43+9*away+(wide-52)*pan
    if t>=11.35 and not f.spoken then f.spoken=true S.say(f.kind) end
    if t>=11.35 then caption.Text=S.lines[f.kind] end
    if t>=13.55 then fade.BackgroundTransparency=1-ease(t,13.55,.95) end
end
local function escaped(f,cam,t)
    local open=ease(t,.65,1.55)
    local walk=ease(t,1.95,3.18)
    local turn=ease(t,4.95,1.46)
    local close=ease(t,6.53,1.32)
    doors(open*(1-close))
    if t>=.65 and not f.opening then S.cue("Door") f.opening=true end
    if t>=2.2 and not f.out then f.out=true S.closeDoorSound() end
    if t>=6.53 and not f.closing then S.cue("Door") f.closing=true end
    if t>=7.85 and not f.closed then
        f.closed=true
        S.closeDoorSound()
        S.cue("Seal")
    end
    local pos=Vector3.new(0,5.2+.1*math.sin(math.pi*walk),17.7+17.8*walk)
    local path=CFrame.new(pos)*CFrame.Angles(0,math.pi*(1-turn),0)
    cam.CFrame=f.from:Lerp(path,ease(t,0,.65))
    cam.FieldOfView=f.fov+(65-f.fov)*ease(t,0,.65)
    if t>=6.55 then
        if not f.spoken then f.spoken=true S.say(f.kind) end
        caption.Text=S.lines[f.kind]
    end
    fade.BackgroundTransparency=1-ease(t,9.3,1.2)
end
function F.ready() return film ~= nil and film.finished==true end
function F.render(s)
    local f,cam=film,workspace.CurrentCamera
    if not f or not cam then return end
    if f.finished then
        updateResult(f,s)
        return
    end
    cam.CameraType=Enum.CameraType.Scriptable
    for p in pairs(f.hidden) do if p.Parent then p.LocalTransparencyModifier=1 end end
    local t=os.clock()-f.start
    if f.kind=="Caught" then lost(f,cam,t) else escaped(f,cam,t) end
    cam.Focus=cam.CFrame*CFrame.new(0,0,-9)
    if t>=R.FilmSeconds[f.kind] then
        f.finished=true
        fade.BackgroundTransparency=0
        local won=f.kind=="Escaped"
        title.Text=won and "Outside, at last." or "Permanent collection"
        caption.Position=UDim2.fromScale(.04,.46)
        if won and s and s.pb then
            title.Position=UDim2.fromScale(.04,.15)
            caption.Position=UDim2.fromScale(.04,.33)
            clockLine.Visible,recordLine.Visible=true,true
            updateResult(f,s)
        end
        local person=(f.victimId and Players:GetPlayerByUserId(f.victimId)) or Players.LocalPlayer
        local consequence=person==Players.LocalPlayer and "You will remain in the frame forever." or "The museum will keep them forever."
        caption.Text=won and S.lines.Escaped or
            (person.DisplayName .. "   /   The Archivist\n" .. consequence)
        retry.Text = "E   /   Another shift        M   /   Main menu"
    end
end
function F.reset()
    local f=film
    if not f then return end
    film=nil
    S.quiet()
    doors(0)
    if f.copy then f.copy:Destroy() end
    for p,old in pairs(f.hidden) do if p.Parent then p.LocalTransparencyModifier=old end end
    local cam=workspace.CurrentCamera
    if cam then
        cam.FieldOfView=f.fov
        cam.Focus=f.focus
        local char=Players.LocalPlayer.Character
        local head=char and char:FindFirstChild("Head")
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        if head then cam.CFrame=CFrame.lookAt(head.Position,head.Position+Vector3.new(0,0,-1)) end
        if hum then cam.CameraSubject=hum end
        cam.CameraType=f.mode
    end
    overlay.Enabled=false
end
return F
