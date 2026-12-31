-- RIVALS | aimbot (enemies only) + wallhack · DeltaLite default
local P,RS,WS = game:GetService("Players"), game:GetService("RunService"), game:GetService("Workspace")
local LP = P.LocalPlayer
local C = {aim=true, esp=true, fov=150, smooth=9, shoot=false, chams=true, box=true, bones=true, name=true, max=800}
local D = Drawing
local function dnew(cls,p) if not D then return end
  local ok,d=pcall(function() local o=D.new(cls) for k,v in pairs(p) do o[k]=v end return o end)
  return ok and d or nil end
local fovC = dnew("Circle",{Color=Color3.fromRGB(255,70,90),Thickness=1.5,Transparency=.6,NumSides=48,Visible=true})
local function tk(p) local t=p.Team
  if t then local ok,c=pcall(function() return t.TeamColor end)
    if ok and c and c~=Enum.TeamColor.White then return c.Name end
    if t.Name~="Neutral" and t.Name~="FFA" then return t.Name end end
  if p.TeamColor~=Enum.TeamColor.White then return p.TeamColor.Name end return nil end
local function mate(p) local a,b=tk(LP),tk(p) return a~=nil and b~=nil and a==b end
local ray=RaycastParams.new() ray.FilterType=Enum.RaycastFilterType.Exclude
local function sees(part) local f={WS.CurrentCamera} if LP.Character then f[#f+1]=LP.Character end
  ray.FilterDescendantsInstances=f local o=WS.CurrentCamera.CFrame.Position
  local h=WS:Raycast(o,part.Position-o,ray)
  return h==nil or h.Instance==part or h.Instance:IsDescendantOf(part.Parent) end
local gui=Instance.new("Folder") gui.Parent=LP:WaitForChild("PlayerGui")
local pool={}
local function get(plr) if pool[plr] then return pool[plr] end local e={}
  e.hl=Instance.new("Highlight") e.hl.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop e.hl.Parent=gui
  e.box=dnew("Square",{Filled=false,Thickness=1}) e.f=dnew("Square",{Filled=true,Transparency=.9})
  e.nm=dnew("Text",{Size=13,Center=true,Outline=true}); e.tr=dnew("Line",{Thickness=1,Transparency=.35})
  pool[plr]=e return e end
local BONES={{"Head","UpperTorso"},{"UpperTorso","LowerTorso"},{"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftHand"},
{"UpperTorso","RightUpperArm"},{"RightUpperArm","RightHand"},{"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftFoot"},
{"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightFoot"}}
local function hide(e) e.hl.Enabled=false
  for _,k in ipairs({"box","f","nm","tr"}) do if e[k] then e[k].Visible=false end end
  for _,l in ipairs(e.b or {}) do l.Visible=false end end
local last=0
RS.RenderStepped:Connect(function()
  local cam=WS.CurrentCamera; if not cam then return end
  local vp=cam.ViewportSize; local ctr=Vector2.new(vp.X/2,vp.Y/2)
  if fovC then fovC.Position=ctr; fovC.Radius=C.fov; fovC.Visible=C.aim end
  local best,bd,bdist=nil,math.huge,0
  for _,plr in ipairs(P:GetPlayers()) do if plr~=LP then
    local ch=plr.Character; local hum=ch and ch:FindFirstChildOfClass("Humanoid")
    local e=get(plr); local m=mate(plr)
    if ch and hum and hum.Health>0 then
      local hrp=ch:FindFirstChild("HumanoidRootPart"); local head=ch:FindFirstChild("Head")
      if hrp and head then
        local col = m and Color3.fromRGB(80,160,255) or Color3.fromRGB(255,70,90)
        local dist=(hrp.Position-cam.CFrame.Position).Magnitude
        e.hl.Adornee=ch; e.hl.Enabled=C.chams and (not m); e.hl.FillColor=col; e.hl.OutlineColor=col
        e.hl.FillTransparency=sees(head) and .55 or .78
        local tv=cam:WorldToViewportPoint(head.Position+Vector3.new(0,.55,0))
        local bv=cam:WorldToViewportPoint(hrp.Position-Vector3.new(0,2.9,0))
        if tv.Z>0 and bv.Z>0 and dist<C.max then
          local hh=math.max(math.abs(bv.Y-tv.Y),16) local ww=hh*.62
          local x=(tv.X+bv.X)/2-ww/2 local y=math.min(tv.Y,bv.Y)
          if e.box then e.box.Visible=C.box e.box.Position=Vector2.new(x,y) e.box.Size=Vector2.new(ww,hh) e.box.Color=col end
          if e.f then e.f.Visible=C.box e.f.Position=Vector2.new(x,y) e.f.Size=Vector2.new(ww,hh) e.f.Color=col end
          if e.nm then e.nm.Visible=C.name e.nm.Text=string.format("%s [%dm]",plr.Name,math.floor(dist)) e.nm.Position=Vector2.new(x+ww/2,y-14) e.nm.Color=col end
          if e.tr then e.tr.Visible=C.name e.tr.From=Vector2.new(vp.X/2,vp.Y) e.tr.To=Vector2.new(x+ww/2,y+hh) e.tr.Color=col end
          e.b=e.b or {}
          for i,pair in ipairs(BONES) do
            local a,z=ch:FindFirstChild(pair[1]),ch:FindFirstChild(pair[2])
            e.b[i]=e.b[i] or dnew("Line",{Thickness=1.2,Transparency=.15}) local ln=e.b[i]
            if C.bones and a and z then local pa=cam:WorldToViewportPoint(a.Position) local pz=cam:WorldToViewportPoint(z.Position)
              ln.Visible=pa.Z>0 and pz.Z>0 ln.From=Vector2.new(pa.X,pa.Y) ln.To=Vector2.new(pz.X,pz.Y) ln.Color=col
            else ln.Visible=false end end
        else hide(e) end
        if C.aim and not m then
          local part=ch:FindFirstChild("Head")
          if part then local sp=cam:WorldToViewportPoint(part.Position)
            if sp.Z>0 then local d=(Vector2.new(sp.X,sp.Y)-ctr).Magnitude
              if d<=C.fov and d<bd and dist<400 and sees(part) then bd,best,bdist=d,part,dist end end end end
      else hide(e) end
    else hide(e) end
  end end
  if best then
    local f=math.clamp(1/math.max(C.smooth,1),.02,1)
    cam.CFrame=cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position,best.Position),f)
    if C.shoot and bdist<60 and os.clock()-last>.09 then last=os.clock() if mouse1click then pcall(mouse1click) end end
  end
end)
print("[Rivals] loaded")
