import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8')
a=s.index('    local function copyLevel7Text(text)');b=s.index('    local zodiacNames = {',a);ui=s[a:b]
a=s.index('    Level7Section:AddButton({\n        Title = "Sao chép log Notify + Zodiac"');b=s.index('    local function teleportLevel7(targets)',a);log=s[a:b]
pre=r'''
local node={}
function node:IsA(c) return self.ClassName==c end
function node:GetChildren() local out={};for _,v in ipairs(self.children) do if v.Parent==self then table.insert(out,v) end end;return out end
function node:GetDescendants() local out={};local function visit(n) for _,v in ipairs(n:GetChildren()) do table.insert(out,v);visit(v) end end;visit(self);return out end
function node:FindFirstChild(n) for _,v in ipairs(self:GetChildren()) do if v.Name==n then return v end end end
function node:GetFullName() return (self.Parent and self.Parent:GetFullName()..'.' or '')..self.Name end
function node:GetAttributes() return self.attributes or {} end
local function new(c,n,p) local o=setmetatable({ClassName=c,Name=n,Parent=p,children={}}, {__index=node});if p then table.insert(p.children,o) end;return o end
local Workspace=new('Folder','Workspace');local server=new('Folder','Server',Workspace);local generated=new('Folder','MapGenerated',server);local rooms=new('Folder','Rooms',generated)
local kinko=new('Model','KinkoRoom',rooms);local dial=new('Model','DialShelf',kinko)
local ReplicatedStorage=new('Folder','ReplicatedStorage');local remote=new('RemoteEvent','Stage7EtoDialEvent',ReplicatedStorage)
local calls={};local shouldError=false
function remote:FireServer(...) if shouldError then error('send fail') end;table.insert(calls,table.pack(...)) end
local notes={};local function notify(t) table.insert(notes,tostring(t)) end;local function runCallback(f) return f end
local inputs,buttons={},{};local Level7Section={}
function Level7Section:AddInput(id,cfg) inputs[id]=cfg.Callback end
function Level7Section:AddButton(cfg) buttons[cfg.Title]=cfg.Callback end
local copied;local setclipboard=function(t) copied=t end
local notifyHistory={'first notice','second notice'}
local reportData;local HttpService={JSONEncode=function(_,value) reportData=value;return 'report-json' end}
local function getLevel7Hints() return {'1?: Khỉ', '2: chưa rõ con', '3?: Hổ'} end
'''
post=r'''
local input=inputs.Level7DialCode;local open=buttons['Open DialShelf (mã nhập)'];assert(input and open)
open();assert(#calls==0 and notes[#notes]:find('Nhập đủ',1,true))
input('1,2,3');open();assert(#calls==1 and calls[1].n==2 and calls[1][2]==dial)
assert(calls[1][1][1]==1 and calls[1][1][2]==2 and calls[1][1][3]==3 and #calls[1][1]==3)
assert(notes[#notes]:find('Đã gửi',1,true) and notes[#notes]:find('kiểm tra',1,true))
input('10, 11, 12');open();assert(#calls==2 and calls[2][1][1]==10 and calls[2][1][2]==11 and calls[2][1][3]==12)
input('774');open();assert(#calls==3 and calls[3][1][1]==7 and calls[3][1][2]==7 and calls[3][1][3]==4)
for _,bad in ipairs({'','0,2,3','13,2,3','1,2','1,2,3,4','10 11 12x','abc','1.5,2,3'}) do input(bad);open();assert(#calls==3,bad) end
input('1,2,3');local duplicate=new('Model','DialShelf',kinko);open();assert(#calls==3 and notes[#notes]:find('duy nhất',1,true));duplicate.Parent=nil
remote.ClassName='Folder';open();assert(#calls==3 and notes[#notes]:find('Stage7EtoDialEvent',1,true));remote.ClassName='RemoteEvent'
shouldError=true;open();assert(#calls==3 and notes[#notes]:find('lỗi',1,true));shouldError=false
local onsen=new('Model','Onsen',rooms);local mirrors=new('Folder','Mirrors',onsen);local mirror=new('Model','Mirror4',mirrors)
local eno=new('Model','EtoNum',mirror);local ep=new('Part','EtoNum',eno);local image=new('ImageLabel','ImageLabel',ep);image.Image='rbxassetid://71788217602282'
local animal=new('MeshPart','Eto',mirror);animal.MeshId='rbxassetid://987';animal.attributes={Animal='unknown'}
local log=buttons['Sao chép log Notify + Zodiac'];assert(log);log();assert(copied=='report-json' and notes[#notes]:find('clipboard',1,true))
assert(reportData.version==2 and reportData.notifications[1]=='first notice' and reportData.hints[2]:find('chưa rõ con',1,true))
assert(#reportData.mirrors==1 and reportData.mirrors[1].name=='Mirror4')
local foundImage,foundMesh=false,false
for _,row in ipairs(reportData.mirrors[1].objects) do if row.Image=='rbxassetid://71788217602282' then foundImage=true end;if row.MeshId=='rbxassetid://987' and row.attributes.Animal=='unknown' then foundMesh=true end end
assert(foundImage and foundMesh)
setclipboard=function() error('clipboard error') end;log();assert(notes[#notes]:find('Không sao chép',1,true))
setclipboard=nil;log();assert(notes[#notes]:find('Không có hàm clipboard',1,true))
print('LEVEL7_DIAL_MANUAL_ARGUMENTS_AND_CLIPBOARD_DIAGNOSTIC_OK')
'''
(OUT/'test_level7_dial_clipboard.luau').write_text(pre+ui+log+post,encoding='utf-8')
