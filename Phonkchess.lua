-- Phonk Chess Helper v1.2 | عرض فقط: يقرأ ChessBattle ولا يرسل شيئاً
local G=(getgenv and getgenv()) or _G
if type(G.__PC_H)=="function" then pcall(G.__PC_H) end
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local LP=Players.LocalPlayer
local band=bit32.band
local INF,MATE,TARGET,FLOOR,MAXD=1e6,30000,-230,-330,8
local BUDGET,SLICE=1.5,0.03
local SPD={{"سريع",0.7},{"متوازن",1.5},{"قوي",3}}
local spdI=2
local VER="v1.2"
local PH=300
local T0=os.clock()
local LOG={}
local function log(s) LOG[#LOG+1]=string.format("[%6.1f] %s",os.clock()-T0,s) if #LOG>500 then table.remove(LOG,1) end end
local alive=true
local queue={}

-- ===== المحرك (0x88) =====
local b={} for i=0,127 do b[i]=0 end
local V={} for r=0,7 do for f=0,7 do V[r*16+f]=true end end
local side,castle,ep=1,0,-1
local ksq={[1]=-1,[-1]=-1}
local VAL={100,320,330,500,900,0}
local KN={33,31,18,14,-33,-31,-18,-14}
local KG={1,-1,16,-16,17,15,-17,-15}
local BDIR={17,15,-17,-15}
local RDIR={1,-1,16,-16}
local KEEP={[4]=12,[0]=13,[7]=14,[116]=3,[112]=7,[119]=11}
local PROMO={5,4,3,2}
local PT={p=1,n=2,b=3,r=4,q=5,k=6}
local LET={"","N","B","R","Q","K"}
local function sqi(n) return (n:byte(2)-49)*16+(n:byte(1)-97) end
local function sqn(s) return string.char(97+s%16)..tostring(math.floor(s/16)+1) end

local function attacked(s,by)
 local q
 if by==1 then
  q=s-15 if V[q] and b[q]==1 then return true end
  q=s-17 if V[q] and b[q]==1 then return true end
 else
  q=s+15 if V[q] and b[q]==-1 then return true end
  q=s+17 if V[q] and b[q]==-1 then return true end
 end
 local n,k=2*by,6*by
 for i=1,8 do q=s+KN[i] if V[q] and b[q]==n then return true end end
 for i=1,8 do q=s+KG[i] if V[q] and b[q]==k then return true end end
 local bi,ro,qu=3*by,4*by,5*by
 for i=1,4 do local d=BDIR[i] q=s+d
  while V[q] do local p=b[q] if p~=0 then if p==bi or p==qu then return true end break end q=q+d end end
 for i=1,4 do local d=RDIR[i] q=s+d
  while V[q] do local p=b[q] if p~=0 then if p==ro or p==qu then return true end break end q=q+d end end
 return false
end

local function gen(co)
 local ms,n={},0
 local sd=side
 for r=0,7 do for f=0,7 do
  local s=r*16+f
  local p=b[s]*sd
  if p>0 then
   if p==1 then
    local fw=16*sd
    local t=s+fw
    local pro=(r==(sd==1 and 6 or 1))
    if V[t] and b[t]==0 then
     if pro then for i=1,4 do n=n+1 ms[n]={s,t,PROMO[i]} end
     elseif not co then
      n=n+1 ms[n]={s,t}
      if r==(sd==1 and 1 or 6) and b[t+fw]==0 then n=n+1 ms[n]={s,t+fw} end
     end
    end
    for j=-1,1,2 do
     local q=t+j
     if V[q] then
      local c=b[q]*sd
      if c<0 then
       if pro then for i=1,4 do n=n+1 ms[n]={s,q,PROMO[i]} end else n=n+1 ms[n]={s,q} end
      elseif q==ep and c==0 then n=n+1 ms[n]={s,q,nil,"e"} end
     end
    end
   elseif p==2 or p==6 then
    local D=(p==2) and KN or KG
    for i=1,8 do
     local q=s+D[i]
     if V[q] then
      local c=b[q]*sd
      if c<0 or (c==0 and not co) then n=n+1 ms[n]={s,q} end
     end
    end
    if p==6 and not co then
     local base=(sd==1) and 0 or 112
     if s==base+4 then
      local kb=(sd==1) and 1 or 4
      local qb=(sd==1) and 2 or 8
      if band(castle,kb)~=0 and b[base+5]==0 and b[base+6]==0 and b[base+7]==4*sd
        and not attacked(s,-sd) and not attacked(base+5,-sd) and not attacked(base+6,-sd) then
       n=n+1 ms[n]={s,base+6,nil,"K"}
      end
      if band(castle,qb)~=0 and b[base+3]==0 and b[base+2]==0 and b[base+1]==0 and b[base]==4*sd
        and not attacked(s,-sd) and not attacked(base+3,-sd) and not attacked(base+2,-sd) then
       n=n+1 ms[n]={s,base+2,nil,"Q"}
      end
     end
    end
   else
    local D,cnt
    if p==3 then D=BDIR cnt=4 elseif p==4 then D=RDIR cnt=4 else D=KG cnt=8 end
    for i=1,cnt do
     local d=D[i] local q=s+d
     while V[q] do
      local c=b[q]*sd
      if c==0 then
       if not co then n=n+1 ms[n]={s,q} end
      else
       if c<0 then n=n+1 ms[n]={s,q} end
       break
      end
      q=q+d
     end
    end
   end
  end
 end end
 return ms
end

local stack,sp={},0
local function make(m)
 local f,t,pr,fl=m[1],m[2],m[3],m[4]
 local sd=side
 local p=b[f]
 sp=sp+1
 local h=stack[sp] if not h then h={} stack[sp]=h end
 h[1]=m h[2]=b[t] h[3]=castle h[4]=ep
 if fl=="e" then local cs=t-16*sd h[5]=b[cs] b[cs]=0 end
 b[t]=pr and pr*sd or p
 b[f]=0
 if fl=="K" then b[t-1]=b[t+1] b[t+1]=0 elseif fl=="Q" then b[t+1]=b[t-2] b[t-2]=0 end
 if p==6*sd then ksq[sd]=t end
 castle=band(castle,KEEP[f] or 15,KEEP[t] or 15)
 if p==sd and (t-f==32 or f-t==32) then ep=math.floor((f+t)/2) else ep=-1 end
 side=-side
end
local function unmake()
 local h=stack[sp] sp=sp-1
 side=-side
 local sd=side
 local m=h[1]
 local f,t,pr,fl=m[1],m[2],m[3],m[4]
 local p=pr and sd or b[t]
 b[f]=p b[t]=h[2]
 if fl=="e" then b[t-16*sd]=h[5] end
 if fl=="K" then b[t+1]=b[t-1] b[t-1]=0 elseif fl=="Q" then b[t-2]=b[t+1] b[t+1]=0 end
 if p==6*sd then ksq[sd]=f end
 castle=h[3] ep=h[4]
end

local function legalRoot()
 local ms=gen(false) local out={} local sd=side
 for i=1,#ms do
  make(ms[i])
  if not attacked(ksq[sd],-sd) then out[#out+1]=ms[i] end
  unmake()
 end
 return out
end

local function eval()
 local sc,np=0,0
 local kp={}
 for r=0,7 do for f=0,7 do
  local p=b[r*16+f]
  if p~=0 then
   local w=p>0
   local a=w and p or -p
   local rr=w and r or 7-r
   local cf=3.5-math.abs(f-3.5)
   local cr=3.5-math.abs(r-3.5)
   local v=VAL[a]
   if a==1 then v=v+rr*8+((rr<5) and cf*4 or 0)
   elseif a==2 then v=v+(cf+cr)*9 np=np+320
   elseif a==3 then v=v+(cf+cr)*4 np=np+330
   elseif a==4 then v=v+((rr==6) and 18 or 0) np=np+500
   elseif a==5 then v=v+(cf+cr)*2 np=np+900
   else kp[#kp+1]={w,f,rr,cf+cr} end
   sc=sc+(w and v or -v)
  end
 end end
 local eg=np<2600
 for i=1,#kp do
  local k=kp[i]
  local v
  if eg then v=k[4]*12
  else v=(k[3]==0) and ((k[2]==6 or k[2]==2 or k[2]==1) and 30 or 0) or -14*k[3] end
  sc=sc+(k[1] and v or -v)
 end
 return sc*side
end

local hist={}
local function order(ms,first)
 for i=1,#ms do
  local m=ms[i] local c=b[m[2]] local k=0
  if c~=0 then local a=b[m[1]] k=VAL[c>0 and c or -c]*10-(a>0 and a or -a)
  else local h=hist[m[1]*128+m[2]] if h then k=h>900 and 900 or h end end
  if m[3] then k=k+(m[3]==5 and 900 or 0) end
  if m[4]=="e" then k=1000 end
  if m==first then k=1e9 end
  m.k=k
 end
 table.sort(ms,function(x,y) return x.k>y.k end)
end

local nodes,tHard,abortF,lastY=0,0,false,0
local function tk()
 nodes=nodes+1
 if nodes%256==0 then
  if #queue>0 then abortF=true return end
  local c=os.clock()
  if c>tHard then abortF=true return end
  if c-lastY>SLICE then task.wait() lastY=os.clock() if #queue>0 then abortF=true end end
 end
end

local function qs(alpha,beta)
 tk() if abortF then return 0 end
 local sd=side
 local stand=eval()
 if stand>=beta then return stand end
 if stand>alpha then alpha=stand end
 local ms=gen(true) order(ms)
 for i=1,#ms do
  local m=ms[i]
  local c=b[m[2]]
  local vv=(c~=0) and VAL[c>0 and c or -c] or 100
  if m[3] or stand+vv+200>=alpha then
   make(m)
   if attacked(ksq[sd],-sd) then unmake()
   else
    local sc=-qs(-beta,-alpha)
    unmake()
    if abortF then return 0 end
    if sc>=beta then return sc end
    if sc>alpha then alpha=sc end
   end
  end
 end
 return alpha
end

local function search(d,alpha,beta,ply,nn)
 tk() if abortF then return 0 end
 local sd=side
 local inchk=attacked(ksq[sd],-sd)
 if inchk and ply<24 then d=d+1 end
 if d<=0 then return qs(alpha,beta) end
 if d>=3 and not nn and not inchk and beta<MATE-100 and beta>-MATE+100 then
  local np=false
  for r=0,7 do
   for f=0,7 do local p=b[r*16+f]*sd if p>=2 and p<=5 then np=true break end end
   if np then break end
  end
  if np then
   local se=ep
   ep=-1 side=-side
   local sc=-search(d-3,-beta,-beta+1,ply+1,true)
   side=-side ep=se
   if abortF then return 0 end
   if sc>=beta then return beta end
  end
 end
 local ms=gen(false) order(ms)
 local best,legal=-INF,0
 for i=1,#ms do
  local m=ms[i]
  local quiet=(b[m[2]]==0) and not m[3] and not m[4]
  make(m)
  if attacked(ksq[sd],-sd) then unmake()
  else
   legal=legal+1
   local sc
   if legal>4 and d>=3 and quiet and not inchk then
    sc=-search(d-2,-alpha-1,-alpha,ply+1)
    if sc>alpha and not abortF then sc=-search(d-1,-beta,-alpha,ply+1) end
   else
    sc=-search(d-1,-beta,-alpha,ply+1)
   end
   unmake()
   if abortF then return 0 end
   if sc>best then
    best=sc
    if sc>alpha then
     alpha=sc
     if alpha>=beta then
      if quiet then local k=m[1]*128+m[2] hist[k]=(hist[k] or 0)+d*d end
      break
     end
    end
   end
  end
 end
 if legal==0 then return inchk and (-MATE+ply) or 0 end
 return best
end

local function perft(d)
 if d==0 then return 1 end
 local ms=gen(false) local n=0 local sd=side
 for i=1,#ms do
  make(ms[i])
  if not attacked(ksq[sd],-sd) then n=n+perft(d-1) end
  unmake()
 end
 return n
end

local function think(amb,onIter)
 local rm=legalRoot()
 if #rm==0 then return nil end
 hist={}
 nodes=0 local t0=os.clock() tHard=t0+BUDGET*1.6 lastY=t0 abortF=false
 local res,depth,first=nil,0,nil
 local maxd=amb and 4 or MAXD
 for d=1,maxd do
  order(rm,first)
  local alpha=-INF
  local cur={}
  for i=1,#rm do
   local m=rm[i]
   make(m)
   local lo=(amb or alpha==-INF) and -INF or (alpha-40)
   local sc=-search(d-1,-INF,-lo,1)
   unmake()
   if abortF then break end
   cur[#cur+1]={m=m,sc=sc,ex=(sc>lo)}
   if sc>alpha then alpha=sc end
  end
  if abortF then break end
  table.sort(cur,function(x,y) return x.sc>y.sc end)
  res=cur depth=d first=cur[1].m
  if os.clock()-t0>BUDGET*0.4 or cur[1].sc>MATE-100 or #rm==1 then break end
  if onIter then onIter(cur,d,nodes,os.clock()-t0) end
 end
 if not res then
  if #queue>0 then return nil end
  res={{m=rm[1],sc=0,ex=false}}
 end
 return res,depth,nodes,os.clock()-t0
end

local function mstr(m)
 local p=b[m[1]] if p<0 then p=-p end
 local cap=(b[m[2]]~=0) or m[4]=="e"
 local s=LET[p]..sqn(m[1])..(cap and "x" or "→")..sqn(m[2])
 if m[3] then s=s.."="..LET[m[3]] end
 return s
end
local function fmt(sc)
 if sc>MATE-100 then return "مات لك" elseif sc<-MATE+100 then return "مات عليك" end
 return string.format("%+.2f",sc/100)
end

local function applyState(st)
 for i=0,127 do b[i]=0 end
 ksq[1],ksq[-1]=-1,-1
 for n,c in pairs(st.pos) do
  if type(n)=="string" and #n==2 and type(c)=="string" and #c==2 then
   local sd=(c:sub(1,1)=="w") and 1 or -1
   local t=PT[c:sub(2,2)]
   if t then
    local s=sqi(n:lower())
    if V[s] then b[s]=t*sd if t==6 then ksq[sd]=s end end
   end
  end
 end
 local sc=tostring(st.side or ""):sub(1,1):lower()
 if sc=="w" then side=1 elseif sc=="b" then side=-1 else side=((st.ply or 0)%2==0) and 1 or -1 end
 castle=0
 local rt=tostring(st.rights or "")
 if rt:find("K",1,true) then castle=castle+1 end
 if rt:find("Q",1,true) then castle=castle+2 end
 if rt:find("k",1,true) then castle=castle+4 end
 if rt:find("q",1,true) then castle=castle+8 end
 ep=-1
 if type(st.ep)=="string" and #st.ep==2 then local e=sqi(st.ep:lower()) if V[e] then ep=e end end
 sp=0
end
local function initState()
 local pos={}
 local back={"r","n","b","q","k","b","n","r"}
 for i=1,8 do
  local f=string.char(96+i)
  pos[f.."1"]="w"..back[i] pos[f.."2"]="wp" pos[f.."7"]="bp" pos[f.."8"]="b"..back[i]
 end
 return {side="w",rights="KQkq",pos=pos,ply=0}
end

applyState(initState())
local pr3=perft(3)
local perftTxt=(pr3==8902) and "8902 ✓" or (tostring(pr3).." ✗")
log("اختبار المحرك perft(3) = "..perftTxt)

-- ===== واجهة =====
local function mk(c,p,par) local o=Instance.new(c) for k,v in pairs(p) do o[k]=v end o.Parent=par return o end
local gui=mk("ScreenGui",{Name="PC_Helper",ResetOnSpawn=false,DisplayOrder=100,IgnoreGuiInset=true},LP:WaitForChild("PlayerGui"))
local panel=mk("Frame",{Size=UDim2.new(0,310,0,PH),Position=UDim2.new(0,6,0,110),BackgroundColor3=Color3.fromRGB(14,14,24),BackgroundTransparency=0.1,BorderSizePixel=0},gui)
local title=mk("TextButton",{Size=UDim2.new(1,-34,0,26),BackgroundColor3=Color3.fromRGB(40,40,90),BorderSizePixel=0,Text="Phonk Chess Helper "..VER.." (اسحب)",TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=false},panel)
local body=mk("Frame",{Position=UDim2.new(0,0,0,26),Size=UDim2.new(1,0,1,-26),BackgroundTransparency=1},panel)
local collapsed=false
mk("TextButton",{Position=UDim2.new(1,-34,0,0),Size=UDim2.new(0,34,0,26),BackgroundColor3=Color3.fromRGB(70,40,40),BorderSizePixel=0,Text="–",TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=16},panel).MouseButton1Click:Connect(function()
 collapsed=not collapsed body.Visible=not collapsed panel.Size=UDim2.new(0,310,0,collapsed and 26 or PH)
end)
local info=mk("TextLabel",{Position=UDim2.new(0,5,0,4),Size=UDim2.new(1,-10,0,150),BackgroundTransparency=1,TextColor3=Color3.fromRGB(230,230,240),Font=Enum.Font.Gotham,TextSize=13,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Right,TextYAlignment=Enum.TextYAlignment.Top,Text=""},body)
local function btn(t,x,y,w,col,fn)
 local o=mk("TextButton",{Position=UDim2.new(0,x,0,y),Size=UDim2.new(0,w,0,32),BackgroundColor3=col,BorderSizePixel=0,Text=t,TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=13},body)
 o.MouseButton1Click:Connect(fn) return o
end
local conns={}
local drag,ds,sp0=false
conns[#conns+1]=title.InputBegan:Connect(function(i)
 if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
  drag=true ds=i.Position sp0=panel.Position
  i.Changed:Connect(function() if i.UserInputState==Enum.UserInputState.End then drag=false end end)
 end
end)
conns[#conns+1]=UIS.InputChanged:Connect(function(i)
 if drag and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then
  local d=i.Position-ds
  panel.Position=UDim2.new(sp0.X.Scale,sp0.X.Offset+d.X,sp0.Y.Scale,sp0.Y.Offset+d.Y)
 end
end)

-- ===== الحالة =====
local myColor,inGame,curSt,ply=nil,false,nil,0
local okN,badN=0,0
local showOn,ambushOn,ambushActive=true,false,false
local arrowsData=nil
local I={st="بانتظار أول نقلة / بدء مباراة",eng="",amb="",mv=""}
local function renderInfo()
 local h=string.format("لوني: %s | ply %d | تحقق ✓%d ✗%d",myColor=="w" and "أبيض" or (myColor=="b" and "أسود" or "؟"),ply or 0,okN,badN)
 info.Text=h.."\n"..I.st.."\n"..I.eng.."\n"..I.amb.."\n"..I.mv.."\nأخضر=الاقتراح • أصفر/برتقالي=بدائل • بنفسجي=نقلة كمين"
end

-- ===== الرسم داخل اللوحة نفسها =====
local cBoard,cHost,ov,lastSig,lastScan=nil,nil,nil,nil,0
local function findBoard()
 local pg=LP:FindFirstChild("PlayerGui") if not pg then return end
 local x=pg:FindFirstChild("ForkStudy")
 for _,n in ipairs({"Backdrop","Stage","Board"}) do x=x and x:FindFirstChild(n) end
 if x then return x end
 if os.clock()-lastScan>3 then
  lastScan=os.clock()
  for _,d in ipairs(pg:GetDescendants()) do
   if d.Name=="Board" and d:FindFirstChild("a1") and d:FindFirstChild("h8") then return d end
  end
 end
end
local function hasLayout(h) for _,c in ipairs(h:GetChildren()) do if c:IsA("UIGridStyleLayout") then return true end end return false end
local function resolve()
 local bo=findBoard() if not bo then return false end
 cBoard=bo
 local h=bo
 for _=1,4 do if h and hasLayout(h) then h=h.Parent end end
 if not h or not h:IsA("GuiObject") then h=bo end
 cHost=h
 if not ov or ov.Parent~=h then
  if ov then pcall(function() ov:Destroy() end) end
  ov=mk("Frame",{Name="PCH_Overlay",Size=UDim2.new(1,0,1,0),Position=UDim2.new(0,0,0,0),BackgroundTransparency=1,BorderSizePixel=0,ZIndex=60,Active=false},h)
 end
 return true
end
local function mkF(col,tr,z) return mk("Frame",{BackgroundColor3=col,BackgroundTransparency=tr,BorderSizePixel=0,ZIndex=z,Active=false,AnchorPoint=Vector2.new(.5,.5)},ov) end
local function cen(name)
 local s=cBoard:FindFirstChild(name) if not s then return end
 local hs=cHost.AbsoluteSize if hs.X<=0 or hs.Y<=0 then return end
 return s.AbsolutePosition+s.AbsoluteSize/2-cHost.AbsolutePosition,s.AbsoluteSize,hs
end
local function hl(name,col,tr)
 local p,sz,hs=cen(name) if not p then return end
 local f=mkF(col,tr,80)
 f.Position=UDim2.fromScale(p.X/hs.X,p.Y/hs.Y) f.Size=UDim2.fromScale(sz.X/hs.X,sz.Y/hs.Y)
end
local function bar(c,len,th,ang,col,hs)
 local f=mkF(col,0.08,90)
 f.Position=UDim2.fromScale(c.X/hs.X,c.Y/hs.Y) f.Size=UDim2.fromScale(len/hs.X,th/hs.Y) f.Rotation=math.deg(ang)
end
local function arrow(a,b2,col)
 local p1,sz,hs=cen(a) local p2=cen(b2)
 if not (p1 and p2) then return end
 local d=p2-p1 local L=d.Magnitude if L<2 then return end
 local u=d.Unit local S=sz.X
 local th,hd=S*0.17,S*0.42
 local s0=p1+u*S*0.15
 local tip=p2-u*S*0.12
 local e=tip-u*th*0.3
 local ang=math.atan2(u.Y,u.X)
 if (e-s0):Dot(u)>0 then bar((s0+e)/2,(e-s0).Magnitude,th,ang,col,hs) end
 for _,sg in ipairs({1,-1}) do
  local a2=ang+sg*math.rad(150)
  bar(tip+Vector2.new(math.cos(a2),math.sin(a2))*hd/2,hd,th,a2,col,hs)
 end
end
local function sigOf()
 local a1=cBoard:FindFirstChild("a1")
 local hp,hs=cHost.AbsolutePosition,cHost.AbsoluteSize
 return string.format("%.0f,%.0f,%.0f,%.0f,%.0f,%.0f",hp.X,hp.Y,hs.X,hs.Y,a1 and a1.AbsolutePosition.X or 0,a1 and a1.AbsolutePosition.Y or 0)
end
local function redraw()
 if not (arrowsData and showOn and inGame) then
  if ov and ov.Parent then ov:ClearAllChildren() end
  lastSig=nil return
 end
 if not resolve() then return end
 ov:ClearAllChildren()
 lastSig=sigOf()
 for _,a in ipairs(arrowsData) do
  if a.hl then hl(a.a,a.col,0.7) hl(a.b,a.col,0.55) end
 end
 for _,a in ipairs(arrowsData) do arrow(a.a,a.b,a.col) end
end
task.spawn(function()
 while alive do
  task.wait(0.4)
  pcall(function()
   if arrowsData and showOn and inGame then
    if not (ov and ov.Parent) or not cBoard or not cBoard.Parent then redraw()
    elseif sigOf()~=lastSig then redraw() end
   end
  end)
 end
end)

-- ===== التحليل =====
local GREEN,YEL,ORG,PUR=Color3.fromRGB(60,230,110),Color3.fromRGB(250,220,60),Color3.fromRGB(255,150,40),Color3.fromRGB(180,90,255)
local legalSet={}
local function refreshLegal()
 legalSet={}
 for _,m in ipairs(legalRoot()) do legalSet[sqn(m[1])..sqn(m[2])]=true end
end
local function estimateColor()
 local bo=findBoard()
 if bo then
  local a1,a8=bo:FindFirstChild("a1"),bo:FindFirstChild("a8")
  if a1 and a8 then return (a1.AbsolutePosition.Y>a8.AbsolutePosition.Y) and "w" or "b" end
 end
 return "w"
end

local function present(res,depth,nn,tt,final,wasAmb)
 local best=res[1] local sug=best
 local sw=false
 I.amb=""
 if wasAmb then
  if best.sc<=TARGET then
   sw=true I.amb="🎭 وصلت للموقف الحرج → الآن أفضل النقلات"
  else
   local pick,pd=nil,1e9
   for _,r in ipairs(res) do
    if r.sc>=FLOOR and r.ex then local dd=math.abs(r.sc-TARGET) if dd<pd then pick,pd=r,dd end end
   end
   if pick then sug=pick I.amb="🎭 كمين: تقييم النقلة "..fmt(sug.sc).." (الأفضل الحقيقي "..fmt(best.sc)..")"
   else sw=true I.amb="🎭 لا نقلة آمنة للكمين → أفضل نقلة" end
  end
 elseif ambushOn then I.amb="🎭 الكمين انتهى → أفضل النقلات" end
 if final and sw then ambushActive=false end
 local amOn=wasAmb and not sw
 local A={}
 local function add(r,col,h) if r then A[#A+1]={a=sqn(r.m[1]),b=sqn(r.m[2]),col=col,hl=h} end end
 if amOn then
  add(sug,PUR,true)
  if sug~=best then add(best,YEL) end
  for _,r in ipairs(res) do if r~=sug and r~=best and r.ex then add(r,ORG) break end end
 else
  add(res[1],GREEN,true)
  if res[2] and res[2].ex then add(res[2],YEL) end
  if res[3] and res[3].ex then add(res[3],ORG) end
 end
 local lines={}
 for i=1,math.min(3,#res) do lines[#lines+1]=string.format("%d) %s  %s%s",i,mstr(res[i].m),res[i].ex and "" or "≤",fmt(res[i].sc)) end
 I.mv=table.concat(lines,"\n")
 local km="مطفأ"
 if ambushOn then km=(amOn or (wasAmb and not final)) and "يعمل" or "انتهى" end
 I.st=(final and "جاهز" or "يتحسّن…").." | كمين: "..km.." | السرعة: "..SPD[spdI][1]
 I.eng=string.format("عمق %d | عقد %d | %.1fث | تقييمك %s",depth,nn,tt,fmt(best.sc))
 arrowsData=A
 renderInfo() redraw()
 return best,sug
end

local function analyse()
 arrowsData=nil redraw()
 if not inGame or not myColor or not curSt then I.st="بانتظار أول نقلة / بدء مباراة" I.eng="" I.amb="" I.mv="" renderInfo() return end
 local mine=(myColor=="w") and 1 or -1
 if ksq[1]<0 or ksq[-1]<0 then I.st="⚠ لم أجد الملكين في الوضع" log("⚠ الملك غير موجود في الوضع المستلم") renderInfo() return end
 if side~=mine then I.st="دور الخصم…" I.eng="" I.amb="" I.mv="" renderInfo() return end
 I.st="يفكّر…" renderInfo()
 local wasAmb=ambushOn and ambushActive
 local res,depth,nn,tt=think(wasAmb,function(cur,d,n,t)
  if d>=2 then present(cur,d,n,t,false,wasAmb) end
 end)
 if not res then return end
 local best,sug=present(res,depth,nn,tt,true,wasAmb)
 log(string.format("🧠 ply %d | عمق %d | %d عقدة | %.1fث | الأفضل %s (%s) | اقتراح %s | سرعة %s",ply or 0,depth,nn,tt,mstr(best.m),fmt(best.sc),mstr(sug.m),SPD[spdI][1]))
end

local working=false
local function worker()
 if working then return end
 working=true
 while #queue>0 do
  local ev=table.remove(queue,1)
  local ok,err=pcall(function()
   if ev.st then
    if curSt and ev.a and ev.b then
     local key=tostring(ev.a):lower()..tostring(ev.b):lower()
     if legalSet[key] then okN=okN+1
     else
      badN=badN+1
      log("⚠ نقلة غير موجودة في قائمتي: "..key.." | قبل ply "..tostring(ply))
     end
    end
    applyState(ev.st) curSt=ev.st refreshLegal()
   end
   if #queue==0 then analyse() end
  end)
  if not ok then log("✗ خطأ: "..tostring(err)) sp=0 end
 end
 working=false
end
local function push(ev) queue[#queue+1]=ev if not working then task.spawn(worker) end end

local seen={}
local function onEvent(kind,data)
 if kind=="list" then return end
 if kind=="start" and type(data)=="table" then
  myColor=(data.color=="w" or data.color=="white") and "w" or "b"
  inGame=true ply=0 curSt=nil
  if ambushOn then ambushActive=true end
  log(string.format("▶ مباراة | لوني %s | بوت %s | %s",tostring(data.color),tostring(data.bot),tostring(data.name)))
  push({st=initState()})
 elseif kind=="move" and type(data)=="table" and type(data.state)=="table" and type(data.state.pos)=="table" then
  inGame=true
  if not myColor then myColor=estimateColor() log("لون مقدَّر من اتجاه اللوحة: "..myColor) end
  ply=data.state.ply or ply
  push({st=data.state,a=data.a,b=data.b})
 elseif kind=="endGame" then
  inGame=false arrowsData=nil redraw()
  local w,rs=type(data)=="table" and data.winner,type(data)=="table" and data.result
  log("■ انتهت المباراة | winner="..tostring(w).." | "..tostring(rs))
  I.st="انتهت المباراة" I.eng="" I.amb="" I.mv="" renderInfo()
 else
  if not seen[tostring(kind)] then
   seen[tostring(kind)]=true
   local ks={}
   if type(data)=="table" then for k,v in pairs(data) do ks[#ks+1]=tostring(k).."="..tostring(v) if #ks>=8 then break end end end
   log("❓ حدث غير معروف: "..tostring(kind).." | "..table.concat(ks,", "))
  end
 end
end

local ce=RS:WaitForChild("ChessBattle",8)
if ce then conns[#conns+1]=ce.OnClientEvent:Connect(onEvent) else log("✗ ChessBattle غير موجود") end

-- ===== الأزرار =====
local bShow,bAmb,bSpd
bShow=btn("العرض: يعمل",5,158,148,Color3.fromRGB(40,120,50),function()
 showOn=not showOn bShow.Text=showOn and "العرض: يعمل" or "العرض: مطفأ"
 bShow.BackgroundColor3=showOn and Color3.fromRGB(40,120,50) or Color3.fromRGB(90,50,50) redraw()
end)
bAmb=btn("كمين: مطفأ",157,158,148,Color3.fromRGB(110,40,40),function()
 ambushOn=not ambushOn ambushActive=ambushOn
 bAmb.Text=ambushOn and "كمين: يعمل" or "كمين: مطفأ"
 bAmb.BackgroundColor3=ambushOn and Color3.fromRGB(40,120,50) or Color3.fromRGB(110,40,40)
 push({re=true})
end)
btn("ارجع الآن",5,196,96,Color3.fromRGB(160,100,20),function() ambushActive=false push({re=true}) end)
btn("اللون",105,196,96,Color3.fromRGB(60,60,90),function()
 myColor=(myColor=="w") and "b" or "w" log("تبديل اللون يدوياً → "..myColor) push({re=true})
end)
local bCopy
bCopy=btn("نسخ التقرير",205,196,100,Color3.fromRGB(40,70,140),function()
 local s=string.format("== Phonk Chess Helper %s | PlaceId %d | perft(3)=%s | تحقق ✓%d ✗%d | سرعة %s\n%s",VER,game.PlaceId,perftTxt,okN,badN,SPD[spdI][1],table.concat(LOG,"\n"))
 local ok1=pcall(function() setclipboard(s) end)
 pcall(function() writefile("PhonkChess_Helper.txt",s) end)
 bCopy.Text=ok1 and "تم النسخ ✓" or "الملف فقط" task.delay(1.5,function() if bCopy.Parent then bCopy.Text="نسخ التقرير" end end)
end)
bSpd=btn("السرعة: "..SPD[spdI][1],5,234,300,Color3.fromRGB(50,80,110),function()
 spdI=spdI%#SPD+1 BUDGET=SPD[spdI][2]
 bSpd.Text="السرعة: "..SPD[spdI][1]
 log("⚙ السرعة → "..SPD[spdI][1].." ("..BUDGET.."ث)")
 push({re=true})
end)
renderInfo()

G.__PC_H=function()
 alive=false
 for _,c in ipairs(conns) do pcall(function() c:Disconnect() end) end
 pcall(function() gui:Destroy() end)
 pcall(function() if ov then ov:Destroy() end end)
 G.__PC_H=nil
end
print("Phonk Chess Helper "..VER.." جاهز | perft(3)="..perftTxt.." | اقتراح أولي سريع ثم يتحسّن | اضغط 'نسخ التقرير' بعد ٦ نقلات على الأقل")
