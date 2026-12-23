-- ROPILOT_VFX_EMIT 3
-- Ported from Roqer (S4US), used with the author's permission.
-- Minified by Ropilot. Readable source: ask Ropilot to explain or edit this module.
--[[ Minified for Ropilot <https://ropilot.ai/> | @Charlie <https://charliem.in/> ]]
local a=game:GetService'ReplicatedStorage'local b=game:GetService'RunService'
local c=game:GetService'TweenService'local d=game:GetService'ContentProvider'
local e={}e.VERSION=3 local f=500 local g=30 local h=0.4 local i=20 local j=10
local k='rbxasset://textures/ropilot/'local l={'Lifetime','SizeEnd',
'TransparencyEnd','SpinEnd','OffsetEnd'}local m={'EmitDelay','EmitCount',
'EmitDuration','Duration','Spin','EffectDuration'}local n=setmetatable({},{
__mode='k'})local function numberAttribute(o,p,q,r)local s=o:GetAttribute(p)if
typeof(s)=='number'and s==s then return s end if s~=nil and r then warn(`VFXEmit: {
o:GetFullName()}.{p} should be a number, got {typeof(s)}`)end return q end
local function enumAttribute(o,p,q,r,s)local t=o:GetAttribute(p)if t==nil then
return r end local u,v=pcall(function()return(q::any)[t]end)if u and v then
return v end if s then warn(`VFXEmit: {o:GetFullName()}.{p} is not a valid {
tostring(q)} name: {tostring(t)}`)end return r end local function isLight(o)
return o:IsA'PointLight'or o:IsA'SpotLight'or o:IsA'SurfaceLight'end
local function everything(o)local p=o:GetDescendants()table.insert(p,o)return p
end local function meshPair(o)if not(o:IsA'Model'or o:IsA'Folder')then return
nil end local p=o:FindFirstChild'Start'local q=o:FindFirstChild'End'if p and q
and p:IsA'BasePart'and q:IsA'BasePart'then return p,q end return nil end
local function vfxFolder()return script.Parent or a:FindFirstChild'VFX'end
local function resolve(o,p)if typeof(o)=='Instance'then return o end if type(o)
=='string'then local q=vfxFolder()local r=q and q:FindFirstChild(o)if r then
return r end error(('Emit: no effect named %q in %s'):format(o,q and q:
GetFullName()or'ReplicatedStorage.VFX'),p or 3)end error(
'Emit: the effect must be a template or its name',p or 3)end local function
toCFrame(o,p)local q=typeof(o)if q=='CFrame'then return o elseif q=='Vector3'
then return CFrame.new(o)elseif q=='Instance'then if o:IsA'Attachment'then
return o.WorldCFrame elseif o:IsA'BasePart'then return o.CFrame elseif o:IsA
'Model'then return o:GetPivot()end end error(
[[Emit: play it at a CFrame, Vector3, part, attachment or model]],p or 3)end
local function place(o,p)if o:IsA'Model'then o:PivotTo(p)return end local q=o.
CFrame for r,s in o:GetDescendants()do if s:IsA'BasePart'then s.CFrame=p*q:
ToObjectSpace(s.CFrame)end end o.CFrame=p end local function timeline(o,p)local
q,r={},{}local s,t=0,0 local function mark(u,v)s=math.max(s,u)t=math.max(t,u+(v
or 0))end for u,v in everything(o)do if v:IsA'ParticleEmitter'then local w=math.
max(numberAttribute(v,'EmitDelay',0,p),0)local x=numberAttribute(v,'EmitCount',
nil,p)local y=numberAttribute(v,'EmitDuration',nil,p)if x~=nil or y~=nil then
local z=v.Lifetime.Max/math.max(v.TimeScale,0.05)if x~=nil then local A=math.
clamp(math.floor(x),0,f)if A~=x and p then warn(`VFXEmit: {v:GetFullName()} EmitCount {
x} was bounded to {A}`)end x=A mark(w,z)end if y~=nil then y=math.max(y,0)mark(w
+y,z)end table.insert(q,{kind='emitter',instance=v,delay=w,count=x,on=y})end
elseif v:IsA'Beam'or v:IsA'Trail'then local w=math.max(numberAttribute(v,
'EmitDelay',0,p),0)local x=numberAttribute(v,'EmitDuration',nil,p)if x~=nil then
x=math.max(x,0)mark(w+x,if v:IsA'Trail'then v.Lifetime else 0)table.insert(q,{
kind='ribbon',instance=v,delay=w,on=x})end elseif isLight(v)then local w=math.
max(numberAttribute(v,'EmitDelay',0,p),0)local x=numberAttribute(v,
'EmitDuration',nil,p)if x~=nil then x=math.max(x,0)mark(w+x)table.insert(q,{kind
='light',instance=v,delay=w,on=x})end else local w,x=meshPair(v)if w then local
y=math.max(numberAttribute(v,'EmitDelay',0,p),0)local z=math.max(
numberAttribute(v,'Duration',h,p),0)mark(y+z)table.insert(r,{kind='mesh',
instance=v,start=w,finish=x,delay=y,duration=z,style=enumAttribute(v,'Easing',
Enum.EasingStyle,Enum.EasingStyle.Quad,p),direction=enumAttribute(v,
'EasingDirection',Enum.EasingDirection,Enum.EasingDirection.Out,p),spin=math.
rad(numberAttribute(v,'Spin',0,p))})end end end for u,v in r do table.insert(q,v
)end return q,s,t end local function effectLength(o,p,q,r)local s=
numberAttribute(o,'EffectDuration',nil,r)local t=if s~=nil then math.max(s,p)
else q return math.clamp(t,0,g),s end function e.duration(o)local p=resolve(o)
local q,r,s=timeline(p,false)return(effectLength(p,r,s,false))end local function
relativeName(o,p)if p==o then return o.Name end local q={}local r=p while r and
r~=o do table.insert(q,1,r.Name)r=r.Parent end return table.concat(q,'.')end
local function textureOf(o)if o:IsA'ParticleEmitter'or o:IsA'Beam'or o:IsA
'Trail'or o:IsA'Decal'then return o.Texture elseif o:IsA'MeshPart'then return o.
TextureID end return nil end function e.check(o)local p=resolve(o)local q={}
local function add(r,s)table.insert(q,relativeName(p,r)..': '..s)end local r=0
for s,t in everything(p)do for u,v in m do local w=t:GetAttribute(v)if w~=nil
and(typeof(w)~='number'or w~=w)then add(t,v..' must be a number, not a '..
typeof(w))end end for u,v in{{'Easing',Enum.EasingStyle},{'EasingDirection',Enum
.EasingDirection}}do local w=t:GetAttribute(v[1])if w~=nil and enumAttribute(t,v
[1],v[2],nil,false)==nil then add(t,('%s %s is not an Enum.%s name'):format(v[1]
,tostring(w),v[1]=='Easing'and'EasingStyle'or'EasingDirection'))end end if t:IsA
'BasePart'then for u,v in l do if t:GetAttribute(v)~=nil then add(t,v..
[[ is no longer read; animate a mesh with a Start/End pair in a Model or Folder]]
)end end end local u=numberAttribute(t,'EmitCount',nil,false)if u and u>f then
add(t,('EmitCount %d is capped at %d'):format(u,f))end if numberAttribute(t,
'EmitDelay',0,false)>g or numberAttribute(t,'EmitDuration',0,false)>g then add(t
,([[timings past %d seconds are cut off: an effect lasts at most %d seconds]]):
format(g,g))end local v=textureOf(t)if type(v)=='string'and v:sub(1,#k)==k then
r+=1 end local w=numberAttribute(t,'EmitDuration',nil,false)if t:IsA
'ParticleEmitter'then if u==nil and w==nil then if t.Enabled and t.Rate>0 then
add(t,
[[has no EmitCount or EmitDuration, so it runs on its own, not slowed or frozen with the effect (fine for an aura; give the effect an EffectDuration)]]
)else add(t,
[[has no EmitCount or EmitDuration and isn't emitting, so it never emits]])end
elseif not(u and u>=1)and not(w and w>0)then add(t,
'EmitCount and EmitDuration are 0, so it never emits')end if t.Orientation==Enum
.ParticleOrientation.VelocityPerpendicular and t.Speed.Max<=0 then add(t,
[[is VelocityPerpendicular with Speed 0, which doesn't draw; set Speed to 0.001]]
)end if t.Texture==''then add(t,'has no Texture')end elseif t:IsA'Beam'or t:IsA
'Trail'or isLight(t)then if w==nil and t:GetAttribute'EmitDelay'~=nil then add(t
,[[has EmitDelay but no EmitDuration, so Emit leaves it as it is]])end if not
isLight(t)and(not t.Attachment0 or not t.Attachment1)then add(t,
'needs both Attachment0 and Attachment1')end end local x,y=t:FindFirstChild
'Start',t:FindFirstChild'End'if t:IsA'Model'or t:IsA'Folder'then if x and y and
not(x:IsA'BasePart'and y:IsA'BasePart')then add(t,(
'Start and End must both be BaseParts, not a %s and a %s'):format(x.ClassName,y.
ClassName))elseif(x or y)and not(x and y)then add(t,if x then
'has a Start but no End, so nothing moves'else
'has an End but no Start, so nothing moves')end elseif x and y and x:IsA
'BasePart'and y:IsA'BasePart'then add(t,
[[holds Start and End, but only a Model or Folder moves them; put them in one]])
end end if p:GetAttribute'Duration'~=nil and meshPair(p)==nil then add(p,
[[Duration only times a Start/End motion; use EffectDuration for how long the effect lasts]]
)end if r>0 then table.insert(q,(
[[%d texture(s) are local previews (rbxasset://textures/ropilot/...), which only show in Studio on this computer: upload them and swap in the asset ids before publishing]]
):format(r))end if e.duration(p)<=0 then table.insert(q,
[[nothing in it has EmitCount, EmitDuration, a Start/End pair or EffectDuration, so it ends as soon as it starts]]
)end return q end function e.preload(o,p)local q=resolve(o)local r=tonumber(p)or
j local s=false task.spawn(function()pcall(d.PreloadAsync,d,{q})s=true end)local
t=os.clock()+r while not s and os.clock()<t do task.wait()end return s end local
o={}o.__index=o local p function o._at(q,r,s)table.insert(q._events,{at=r,run=s}
)end function o._over(q,r,s,t)table.insert(q._tracks,{from=r,seconds=math.max(s,
1e-3),step=t})end function o._emitter(q,r)local s=r.instance local t=s.TimeScale
q._timeScales[s]=t q._restore[s]={Enabled=s.Enabled,TimeScale=t}s.Enabled=false
if r.count~=nil then q:_at(r.delay,function()s:Emit(r.count)end)end if r.on~=nil
then q:_at(r.delay,function()s.Enabled=true end)q:_at(r.delay+r.on,function()s.
Enabled=false end)end end function o._ribbon(q,r)local s=r.instance local t={
Enabled=s.Enabled}q._restore[s]=t s.Enabled=false q:_at(r.delay,function()s.
Enabled=true end)q:_at(r.delay+r.on,function()s.Enabled=false end)if s:IsA
'Trail'then t.Lifetime=s.Lifetime table.insert(q._trails,{trail=s,lifetime=s.
Lifetime})else t.TextureSpeed=s.TextureSpeed q._beams[s]=s.TextureSpeed end end
function o._light(q,r)local s=r.instance local t=s.Brightness q._restore[s]={
Enabled=s.Enabled,Brightness=t}s.Enabled=false q:_at(r.delay,function()s.Enabled
=true end)q:_over(r.delay,r.on,function(u)s.Brightness=t*(1-c:GetValue(u,Enum.
EasingStyle.Quad,Enum.EasingDirection.Out))end)q:_at(r.delay+r.on,function()s.
Enabled=false end)end function o._mesh(q,r)local s,t=r.start,r.finish local u={
CFrame=s.CFrame,Size=s.Size,Transparency=s.Transparency,Color=s.Color}local v={
CFrame=t.CFrame,Size=t.Size,Transparency=t.Transparency,Color=t.Color}local w=q.
_origin:ToObjectSpace(u.CFrame)local x=q._origin:ToObjectSpace(v.CFrame)local y=
s:FindFirstChildOfClass'SpecialMesh'local z=t:FindFirstChildOfClass'SpecialMesh'
local A=y and y.Scale local B=z and z.Scale if y then q._restore[y]={Scale=A}end
local C={}for D,E in s:GetChildren()do if E:IsA'Decal'then local F=t:
FindFirstChild(E.Name)local G=if F and F:IsA'Decal'then F.Transparency else E.
Transparency table.insert(C,{decal=E,from=E.Transparency,to=G})q._restore[E]={
Transparency=E.Transparency}E.Transparency=1 end end if q._owned then t:Destroy(
)else q._restore[t]={Transparency=t.Transparency}t.Transparency=1 end q._restore
[s]=u s.Transparency=1 local D=r.spin q:_over(r.delay,r.duration,function(E)
local F=c:GetValue(E,r.style,r.direction)s.CFrame=q._placement*w:Lerp(x,F)*
CFrame.Angles(0,D*F,0)s.Size=u.Size:Lerp(v.Size,F)s.Transparency=u.Transparency+
(v.Transparency-u.Transparency)*F s.Color=u.Color:Lerp(v.Color,F)if y and A and
B then y.Scale=A:Lerp(B,F)end for G,H in C do H.decal.Transparency=H.from+(H.to-
H.from)*F end if E>=1 then s.Transparency=1 for G,H in C do H.decal.Transparency
=1 end end end)end function o._applyScale(q,r)q._scale=r for s,t in q.
_timeScales do s.TimeScale=t*r end for s,t in q._trails do local u=t.lifetime t.
trail.Lifetime=math.min(u/math.max(r,u/i,1e-6),i)end for s,t in q._beams do s.
TextureSpeed=t*r end for s,t in q._children do if t.handle and not t.handle.
finished then t.handle:_applyScale(r)end end end function o.setTimeScale(q,r)if
q.finished then return end q._freezeToken=nil q:_applyScale(math.clamp(tonumber(
r)or 1,0,1))end o.setSpeed=o.setTimeScale function o.freeze(q,r)if q.finished
then return end if q._freezeToken==nil then q._resume=q._scale end local s={}q.
_freezeToken=s q:_applyScale(0)task.delay(math.max(tonumber(r)or 0,0),function()
if q._freezeToken==s and not q.finished then q._freezeToken=nil q:_applyScale(q.
_resume)end end)end function o.getTime(q)return q.time end function o.getSpeed(q
)return q._scale end function o.isDone(q)return q.finished end function o.onDone
(q,r)if q.finished then task.spawn(r)else table.insert(q._onDone,r)end end
function o.onStep(q,r)table.insert(q._onStep,r)end function o.add(q,r,s,t)
resolve(r)if s~=nil then toCFrame(s)elseif not(q.root:IsA'Model'or q.root:IsA
'BasePart')then error('Emit: add needs where to play the effect',2)end table.
insert(q._children,{effect=r,at=s,delay=math.max(tonumber(t)or q.time,0)})end
function o._advance(q,r)if q.finished then return end q.time+=r if q._follow
then if not q._follow.Parent then q:stop()return end q._placement=toCFrame(q.
_follow)*q._offset place(q.root,q._placement)end for s,t in table.clone(q.
_onStep)do local u,v=pcall(t,q.time,r)if not u then warn(`VFXEmit: onStep error: {
v}`)end end if q.finished then return end local s=q.time local t={}for u,v in q.
_events do if v.at<=s then v.run()else table.insert(t,v)end end q._events=t
local u={}for v,w in q._tracks do if s>=w.from then local x=math.min((s-w.from)/
w.seconds,1)w.step(x)if x<1 then table.insert(u,w)end else table.insert(u,w)end
end q._tracks=u local v=true for w,x in q._children do if not x.handle and s>=x.
delay then local y=x.at or q.root:GetPivot()local z,A=pcall(p,x.effect,y,{parent
=q._childParent})if z then x.handle=A A:_applyScale(q._scale)A:_advance(s-x.
delay)else warn(`VFXEmit: {A}`)x.handle={finished=true}end elseif x.handle and
not x.handle.finished then x.handle:_advance(r)end if not(x.handle and x.handle.
finished)then v=false end end if s>=q.duration and v then q:stop()end end
local function isGone(q)local r,s=pcall(function()return q:IsDescendantOf(game)
end)return r and not s end function o._cleanupSteps(q)local r={}local function
add(s,t,u)table.insert(r,{name=s,run=t,target=u})end add(
'disconnect from Heartbeat',function()if q._connection then q._connection:
Disconnect()q._connection=nil end end)for s,t in q._children do if t.handle and
t.handle.stop then add(`stop added effect {s}`,function()local u,v=t.handle:
stop()if u==false then error(table.concat(v,'; '),0)end end)end end if q._owned
then add(`destroy {q.root:GetFullName()}`,function()q.root:Destroy()end,q.root)
else for s,t in q._restore do for u,v in t do add(`restore {s:GetFullName()}.{u}`
,function()local w:any=s w[u]=v end,s)end end end return r end function o.stop(q
)if not q.finished then q.finished=true q._freezeToken=nil q._pending=q:
_cleanupSteps()end local r=q._pending local s={}if r then local t={}for u,v in r
do local w,x=pcall(v.run)if not w and not(v.target and isGone(v.target))then
table.insert(t,v)table.insert(s,`{v.name}: {x}`)end end q._pending=if#t>0 then t
else nil if q._pending==nil and n[q.root]==q then n[q.root]=nil end end if not q
._doneFired then q._doneFired=true for t,u in q._onDone do task.spawn(u)end
table.clear(q._onDone)end if#s>0 then warn(`VFXEmit: stopping {q.root.Name} didn't finish; call stop() again. {
table.concat(s,'; ')}`)return false,s end return true end local function start(q
,r,s,t)local u,v,w=timeline(q,true)local x,y=effectLength(q,v,w,true)if y==nil
and#u==0 then warn(`VFXEmit: nothing under {q:GetFullName()} has EmitCount, EmitDuration or Start/End to play`
)end local z=setmetatable({root=q,model=q,time=0,finished=false,duration=x,
_owned=r,_scale=1,_events={},_tracks={},_timeScales={},_trails={},_beams={},
_restore={},_children={},_onDone={},_onStep={},_origin=t or CFrame.identity,
_placement=t or CFrame.identity,_childParent=s.parent or workspace},o)if type(s.
onDone)=='function'then table.insert(z._onDone,s.onDone)end if r then for A,B in
everything(q)do if B:IsA'BasePart'then B.Anchored=true B.CanCollide=false B.
CanQuery=false B.CanTouch=false B.CastShadow=false end end end for A,B in u do
if B.kind=='emitter'then z:_emitter(B)elseif B.kind=='ribbon'then z:_ribbon(B)
elseif B.kind=='light'then z:_light(B)else z:_mesh(B)end end z:_applyScale(math.
clamp(tonumber(s.timeScale or s.speed)or 1,0,1))return z end function p(q,r,s)
local t=resolve(q,4)if not(t:IsA'Model'or t:IsA'BasePart')then error(`Emit.play: {
t:GetFullName()} must be a Model or a BasePart`,4)end local u=s.follow local v=
if typeof(s.offset)=='CFrame'then s.offset else CFrame.identity local w=if u~=
nil then toCFrame(u,4)*v else toCFrame(r,4)local x=t:Clone()if x==nil then
error(`Emit.play: {t:GetFullName()} can't be copied; turn its Archivable back on`
,4)end place(x,w)local y=start(x,true,s,if u~=nil then w else nil)y._follow=u y.
_offset=v x.Parent=s.parent or workspace return y end local function drive(q)q:
_advance(0)if not q.finished then q._connection=b.Heartbeat:Connect(function(r)q
:_advance(r*q._scale)end)end return q end function e.play(q,r,s)return drive(p(q
,r,s or{}))end function e.emit(q,r)if typeof(q)~='Instance'then error(
'Emit.emit: pass the instance whose effects should play',2)end local s=n[q]if s
then local t,u=s:stop()if t==false then error(`Emit.emit: the previous play of {
q:GetFullName()} couldn't be put back, so it can't play again yet: {table.
concat(u,'; ')}`,2)end end local t=start(q,false,r or{},nil)n[q]=t return drive(
t)end return e
