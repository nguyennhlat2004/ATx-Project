import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8')
assert s.count('Title = "Open Safe (Hint Paper)"') == 1
assert 'Main:AddSection("Open Safe")' not in s
assert 'Auto Open Safe (Beta)' not in s and 'AutoSafe' not in s and 'VirtualInputManager' not in s
assert 'safeSpy' not in s and 'Safe Spy' not in s and 'hookmetamethod' not in s
a=s.index('    do\n    (function()\n        -- User-requested SafeLock event:');b=s.index('    local Level4Teleport = ',a);code=s[a:b]
assert 'safeInput' not in code and 'VirtualInputManager' not in code and 'MemoTextColorUpdateEvent' not in code
pre=r'''
local vmt={};vmt.__index=function(t,k) if k=='Magnitude' then return math.sqrt(t.X*t.X+t.Y*t.Y+t.Z*t.Z) end end
vmt.__sub=function(a,b) return setmetatable({X=a.X-b.X,Y=a.Y-b.Y,Z=a.Z-b.Z},vmt) end
local function vec(x) return setmetatable({X=x,Y=0,Z=0},vmt) end
local node={}
function node:IsA(c) return self.ClassName==c end
function node:GetChildren() local out={};for _,v in ipairs(self.children) do if v.Parent==self then table.insert(out,v) end end;return out end
function node:FindFirstChild(n) for _,v in ipairs(self:GetChildren()) do if v.Name==n then return v end end end
local function new(c,n,p) local o=setmetatable({ClassName=c,Name=n,Parent=p,children={}}, {__index=node});if p then table.insert(p.children,o) end;return o end
local world=new('Folder','World');local mapFolder=new('Folder','Rooms',world)
local room=new('Model','Room',mapFolder);local props=new('Model','Props',room);local safe=new('Model','Safe',props);safe.position=vec(10)
local room2=new('Model','Room',mapFolder);local props2=new('Model','Props',room2);local safe2=new('Model','Safe',props2);safe2.position=vec(50)
local notProps=new('Model','Other',room);local decoy=new('Model','Safe',notProps);decoy.position=vec(1)
local paper=new('Model','HintPaper',room);local label={Text='GGD'};local mapPapers={[paper]=true}
local hintLabels={[paper]=label};local function hintLabel(p) return hintLabels[p] end
local function findPosition(o) return o.position and {Position=o.position} or nil end
local character=new('Model','Character',world);local root=new('Part','HumanoidRootPart',character);root.Position=vec(0)
local Players={LocalPlayer={Character=character}}
local ReplicatedStorage=new('Folder','ReplicatedStorage',world);local handler=new('Folder','RoomHandler',ReplicatedStorage);local remote=new('RemoteEvent','SafeLock',handler)
local calls={};local shouldError=false
function remote:FireServer(...) if shouldError then error('simulated send error') end;table.insert(calls,table.pack(...)) end
local notes={};local function notify(t) table.insert(notes,tostring(t)) end
local function refreshPaths() end;local function runCallback(f) return f end
local function teleportSafeKey() end;local function teleportOfuda() end;local function teleportSafe() end;local function teleportHint() end;local function showHintPaper() end
local buttons,sections={},{};local Main={}
function Main:AddSection(title) local section={};sections[title]=section;function section:AddButton(cfg) self[cfg.Title]=cfg.Callback;buttons[cfg.Title]=cfg.Callback end;return section end
'''
post=r'''
assert(sections['Teleport · Level 2'] and sections['Teleport · Level 3'] and not sections['Open Safe'])
local click=sections['Teleport · Level 2']['Open Safe (Hint Paper)'];local click3=sections['Teleport · Level 3']['Open Safe (Hint Paper)'];assert(type(click)=='function' and type(click3)=='function')
click();assert(#calls==1 and calls[1].n==2 and calls[1][2]==safe)
assert(calls[1][1][1]==7 and calls[1][1][2]==7 and calls[1][1][3]==4 and #calls[1][1]==3)
assert(#notes==0,'successful FireServer is not announced as success')
-- Multiple same-code copies are allowed; a different Hint Paper blocks sending.
local paper2=new('Model','HintPaper',room2);hintLabels[paper2]={Text='G G D'};mapPapers[paper2]=true
click3();assert(#calls==2 and calls[2][2]==safe)
hintLabels[paper2].Text='ABC';click();assert(#calls==2 and notes[#notes]:find('khác nhau',1,true))
mapPapers[paper2]=nil
-- Numeric positions may use 10-12 with separators.
label.Text='10, 11, 12';click();assert(#calls==3 and calls[3][1][1]==10 and calls[3][1][2]==11 and calls[3][1][3]==12)
label.Text='774';click();assert(#calls==4 and calls[4][1][1]==7 and calls[4][1][2]==7 and calls[4][1][3]==4)
-- Reject unknown kana and invalid/out-of-range or incomplete strings rather than guessing.
for _,bad in ipairs({'ニルイ','13,2,3','AA','GGD more','0,7,4',''}) do label.Text=bad;click();assert(#calls==4,bad) end
-- A different/absent remote or safe must not cause an invocation.
label.Text='GGD';remote.ClassName='Folder';click();assert(#calls==4 and notes[#notes]:find('RemoteEvent',1,true));remote.ClassName='RemoteEvent'
safe.Parent=nil;safe2.Parent=nil;click();assert(#calls==4 and notes[#notes]:find('Room.Props.Safe',1,true))
safe.Parent=props;safe2.Parent=props2
-- The nearest exact Room.Props.Safe is chosen, not an unrelated model named Safe.
root.Position=vec(49);click();assert(#calls==5 and calls[5][2]==safe2)
-- When a fire raises, there is no retry.
shouldError=true;click();assert(#calls==5 and notes[#notes]:find('Gửi SafeLock lỗi',1,true))
print('SAFE_HINT_PAPER_FIRE_ONCE_EXACT_ARGS_AND_GUARDS_OK')
'''
(OUT/'test_safe_current.luau').write_text(pre+code+post,encoding='utf-8')
