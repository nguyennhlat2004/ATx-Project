import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8');a=s.index('    local level8Targets = (function()');b=s.index('    local function collectEsp()',a);level8=s[a:b]
a=s.index('    local Level8Section = Chapter2:AddSection("Level 8")');b=s.index('    end -- Chapter 2 UI and Level 7/8/9 helpers',a);ui=s[a:b]
pre=r'''
local vmt={};vmt.__index=function(t,k) if k=='Magnitude' then return math.sqrt(t.X*t.X+t.Y*t.Y+t.Z*t.Z) end end
vmt.__sub=function(a,b) return setmetatable({X=a.X-b.X,Y=a.Y-b.Y,Z=a.Z-b.Z},vmt) end
local function vec(x) return setmetatable({X=x,Y=0,Z=0},vmt) end
local node={}
function node:IsA(c) return self.ClassName==c or (c=='BasePart' and self.ClassName=='Part') end
function node:GetChildren() local o={};for _,v in ipairs(self.children) do if v.Parent==self then table.insert(o,v) end end;return o end
function node:GetDescendants() local out={};local function visit(n) for _,c in ipairs(n:GetChildren()) do table.insert(out,c);visit(c) end end;visit(self);return out end
function node:FindFirstChild(n,r) for _,v in ipairs(r and self:GetDescendants() or self:GetChildren()) do if v.Name==n then return v end end end
function node:FindFirstChildWhichIsA(c,r) for _,v in ipairs(r and self:GetDescendants() or self:GetChildren()) do if v:IsA(c) then return v end end end
local function new(c,n,p) local o=setmetatable({ClassName=c,Name=n,Parent=p,children={}}, {__index=node});if p then table.insert(p.children,o) end;return o end
local world=new('Folder','World');local mapFolder=new('Folder','Rooms',world);local room=new('Model','TsuzuraRoom',mapFolder)
local function part(n,p,x) local o=new('Part',n,p);o.Position=vec(x);return o end
local function box(x) local model=new('Model','Tsuzura',room);local part=part('Box',model,x);local prompt=new('ProximityPrompt','Open',part);prompt.Enabled=true;prompt.ActionText='Open';prompt.MaxActivationDistance=5;return part,prompt,model end
local box1,p1=box(0);local box2,p2=box(20);local box3,p3=box(40)
local kids=new('Folder','Kids',room);local kid=part('Kid',kids,18)
local function renderPart(o) if o:IsA('BasePart') then return o end;if o:IsA('Model') then return o.PrimaryPart or o:FindFirstChildWhichIsA('BasePart',true) end end
'''
post=r'''
local all,pred=level8Targets();assert(pred[box2] and not pred[box1])
-- Removal of the Kid keeps the exact predicted box, without keeping the Kid model.
kid.Parent=nil;all,pred=level8Targets();assert(pred[box2] and not pred[box1])
-- A new live Kid replaces the earlier round's prediction.
kid.Parent=kids;kid.Position=vec(1);all,pred=level8Targets();assert(pred[box1] and not pred[box2])
kid.Parent=nil;all,pred=level8Targets();assert(pred[box1])
-- Preserve each vanished Kid's box even while another Kid remains visible.
local kid2=part('Kid2',kids,39);kid.Parent=kids;kid.Position=vec(1);all,pred=level8Targets();assert(pred[box1] and pred[box3])
kid2.Parent=nil;kid.Position=vec(19);all,pred=level8Targets();assert(pred[box2] and pred[box3] and not pred[box1])
kid.Parent=nil;all,pred=level8Targets();assert(pred[box2] and pred[box3])
-- Start a new attempt, then reparent/remove the saved box.
level8Targets(true);kid.Parent=kids;kid.Position=vec(1);all,pred=level8Targets();assert(pred[box1]);kid.Parent=nil
box1.Parent=nil;all,pred=level8Targets();assert(not next(pred))
-- Equal-distance candidates are all retained when Kid disappears.
kid.Parent=kids;kid.Position=vec(30);all,pred=level8Targets();assert(pred[box2] and pred[box3]);kid.Parent=nil;all,pred=level8Targets();assert(pred[box2] and pred[box3])
-- Explicit reset and map replacement clear stale memory.
level8Targets(true);all,pred=level8Targets();assert(not next(pred))
kid.Parent=kids;kid.Position=vec(19);all,pred=level8Targets();assert(pred[box2]);kid.Parent=nil
local oldMap=mapFolder;mapFolder=new('Folder','Rooms2',world);all,pred=level8Targets();assert(not next(pred));mapFolder=oldMap;all,pred=level8Targets();assert(not next(pred))
'''
workerpre=r'''
local toggles,buttons={},{};local section={}
function section:AddToggle(id,cfg) toggles[id]=cfg.Callback;return {SetValue=function(_,v) cfg.Callback(v) end} end
function section:AddButton(cfg) buttons[cfg.Title]=cfg.Callback end
local Chapter2={AddSection=function() return section end}
local alive,farmEnabled,ropeActive,flyActive=true,false,false,false;local espSelection={};local function collectEsp() end;local function refreshPaths() end
local function runCallback(f) return f end
local errors={};local function guarded(f) local ok,e=pcall(f);if not ok then table.insert(errors,tostring(e)) end end;local function notify(e) table.insert(errors,tostring(e)) end
local root={Position=vec(50)};local function characterRoot() return {},root end;local function promptPosition(p) return p.Parent and p.Parent.Position end
local tick=0;local os={clock=function() return tick end};local fires={};local function fireproximityprompt(p) table.insert(fires,p) end
local function teleportTo(pos,_,_,_,_,_,cancel) if cancel() then error('PETAPETA_FARM_INTERRUPTED') end;root.Position=pos end
local workers={};local task={wait=function() coroutine.yield() end};function task.spawn(f) table.insert(workers,coroutine.create(f)) end
'''
workerpost=r'''
assert(toggles.Level8AutoKidBox and toggles.Level8KidGuessEsp and buttons['Xóa hộp Kid đã lưu'])
-- Observer remembers a Kid even when movement is paused by Farm.
toggles.Level8AutoKidBox(true);farmEnabled=true;kid.Parent=kids;kid.Position=vec(19)
local function run(i) local ok,e=coroutine.resume(workers[i]);assert(ok,tostring(e)) end
assert(#workers==2);run(1);kid.Parent=nil;farmEnabled=false;tick=.2;run(2)
assert(#fires==1 and fires[1]==p2,'auto should use last remembered box')
-- User reset while Kid is absent clears the persisted target.
buttons['Xóa hộp Kid đã lưu']();tick=2;run(2);assert(#fires==1)
assert(#errors==0,table.concat(errors,';'))
print('LEVEL8_KID_MEMORY_AUTO_RESET_AND_MAP_CHANGE_OK')
'''
(OUT/'test_level8_kid_memory.luau').write_text(pre+level8+post+workerpre+ui+workerpost,encoding='utf-8')
