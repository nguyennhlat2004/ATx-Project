import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8');a=s.index('    local zodiacNames = {');b=s.index('    Level7Section:AddButton({\n        Title = "Notify Zodiac Code"',a);code=s[a:b]
pre=r'''
local node={}
function node:IsA(c) return self.ClassName==c or (c=='ValueBase' and self.ClassName=='StringValue') end
function node:GetChildren() local out={};for _,v in ipairs(self.children) do if v.Parent==self then table.insert(out,v) end end;return out end
function node:GetDescendants() local out={};local function scan(n) for _,v in ipairs(n:GetChildren()) do table.insert(out,v);scan(v) end end;scan(self);return out end
function node:FindFirstChild(n,r) for _,v in ipairs(r and self:GetDescendants() or self:GetChildren()) do if v.Name==n then return v end end end
local function new(c,n,p) local o=setmetatable({ClassName=c,Name=n,Parent=p,children={}}, {__index=node});if p then table.insert(p.children,o) end;return o end
local Workspace=new('Folder','Workspace');local server=new('Folder','Server',Workspace);local generated=new('Folder','MapGenerated',server);local rooms=new('Folder','Rooms',generated)
local onsen=new('Model','Onsen',rooms);local mirrors=new('Folder','Mirrors',onsen);local mirror2=new('Model','Mirror2',mirrors)
local numberPart=new('Model','EtoNum',mirror2);local inner=new('Part','EtoNum',numberPart);local image=new('ImageLabel','ImageLabel',inner)
image.Image='rbxassetid://71788217602282';image.ImageRectSize={X=0,Y=0};image.ImageRectOffset={X=0,Y=0}
local client=new('Folder','Client',Workspace);local mirror=new('Folder','Mirror',client);local mirrorRooms=new('Folder','Rooms',mirror)
local clientOnsen=new('Model','Onsen',mirrorRooms);local clientMirrors=new('Folder','Mirrors',clientOnsen);local clientM2=new('Model','Mirror2',clientMirrors)
local function text() return table.concat(getLevel7Hints(),'\n') end
'''
# text() must come after getLevel7Hints, not before its lexical declaration
pre=pre.replace("local function text() return table.concat(getLevel7Hints(),'\\n') end\n",'')
post=r'''
local function text() return table.concat(getLevel7Hints(),'\n') end
-- The supplied public asset is a circled digit 2; do not claim an animal from the image alone.
local t=text();assert(t:find('2: đã thấy ảnh số, chưa đọc được con vật.',1,true) and t:find('Onsen Mirror2: ảnh số 2, chưa rõ con.',1,true));assert(not t:find('2: chưa đủ dữ liệu',1,true))
-- A nested Eto can carry an animal as a Value; pair with the number in the same mirror.
local group=new('Folder','Details',mirror2);local eto=new('Model','Eto',group);local val=new('StringValue','Animal',eto);val.Value='辰'
t=text();assert(t:find('2?: Rồng',1,true) and t:find('Onsen',1,true))
-- Text can also name the animal, including romanized Japanese.
val.Value='unknown';local label=new('TextLabel','AnimalLabel',eto);label.Text='tora'
t=text();assert(t:find('2?: Hổ',1,true))
-- Replicated counterpart at the identical Onsen/Mirrors/Mirror2 path can supply the animal.
group.Parent=nil;local clientEto=new('Model','Eto',clientM2);new('Model','dog',clientEto)
t=text();assert(t:find('2?: Chó',1,true) and t:find('Onsen',1,true))
-- Cropped sprite is not decoded solely from its parent asset id.
image.ImageRectSize={X=64,Y=64};t=text();assert(t:find('chưa rõ số',1,true) and not t:find('2: đã thấy ảnh số',1,true))
-- Conflicting observed references must not guess that a shared image means 1 or 2.
image.ImageRectSize={X=0,Y=0};local no1=new('Folder','No1',numberPart);local ref=new('ImageLabel','Ref',no1);ref.Image=image.Image;ref.ImageRectSize={X=0,Y=0};ref.ImageRectOffset={X=0,Y=0}
t=text();assert(t:find('chưa rõ số',1,true))
-- Client-only mirror data must still be scanned when server Onsen is absent.
onsen.Parent=nil;local cn=new('Model','EtoNum',clientM2);local ci=new('Part','EtoNum',cn);local cli=new('ImageLabel','ImageLabel',ci)
cli.Image=image.Image;cli.ImageRectSize={X=0,Y=0};cli.ImageRectOffset={X=0,Y=0};t=text();assert(t:find('2?: Chó',1,true) and t:find('Onsen',1,true))
print('LEVEL7_ONSEN_VERIFIED_2_NESTED_ETO_AND_NO_GUESS_OK')
'''
(OUT/'test_level7_onsen.luau').write_text(pre+code+post,encoding='utf-8')
