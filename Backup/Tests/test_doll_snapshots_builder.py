import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8')
a=s.index('    do\n    (function()\n        -- Diagnostic only: the game-specific Doll board');b=s.index('    local Level5Teleport = ',a);code=s[a:b]
assert 'FireServer' not in code and 'hookmetamethod' not in code and 'fireproximityprompt' not in code
pre=r'''
local node={}
function node:GetChildren() local result={};for _,n in ipairs(self.children) do if n.Parent==self then table.insert(result,n) end end;return result end
function node:GetDescendants() local result={};local function visit(n) for _,v in ipairs(n:GetChildren()) do table.insert(result,v);visit(v) end end;visit(self);return result end
function node:FindFirstChild(name) for _,n in ipairs(self:GetChildren()) do if n.Name==name then return n end end end
function node:GetAttributes() return self.attributes or {} end
function node:GetFullName() return (self.Parent and self.Parent:GetFullName()..'.' or '')..self.Name end
local function new(class,name,parent) local n=setmetatable({Name=name,ClassName=class,Parent=parent,children={}}, {__index=node});if parent then table.insert(parent.children,n) end;return n end
local world=new('Model','Workspace');local dollHouse=new('Model','DollHouseGimic',world);local paper=new('Part','Paper',dollHouse)
local point=new('Part','GimicPromptPoint',dollHouse);local prompt=new('ProximityPrompt','MoveDolls',point);prompt.ActionText='Move'
local red=new('Part','Red',dollHouse);red.CFrame='start-red';red.attributes={slot=1}
local player=new('Player','Player');local pg=new('PlayerGui','PlayerGui',player);local gameUI=new('ScreenGui','GameUI',pg)
local board=new('Frame','DollBoard',gameUI);local tile=new('ImageButton','Blue',board);tile.Position='start-blue';tile.Image='rbxassetid://123'
local safe=new('Frame','SafeLockUI',gameUI);local safeText=new('TextLabel','Code',safe);safeText.Text='must-not-log'
local chat=new('Frame','ChatFrame',gameUI);local chatText=new('TextLabel','Message',chat);chatText.Text='must-not-log'
local Players={LocalPlayer=player};local dollRoomPapers={[paper]=true};local dollMovePrompts={[prompt]=true}
local function refreshPaths() end;local function runCallback(f) return f end
local notifications,buttons={},{};local function notify(text) table.insert(notifications,text) end
local Level4Teleport={AddButton=function(_,cfg) buttons[cfg.Title]=cfg.Callback end}
local report,copied;local HttpService={JSONEncode=function(_,value) report=value;return 'doll-json' end}
local setclipboard=function(t) copied=t end
'''
post=r'''
local before=buttons['Doll: lưu trạng thái trước khi đổi'];local after=buttons['Doll: sao chép log sau khi đổi'];assert(before and after)
before();assert(notifications[#notifications]:find('2 Doll',1,true));red.CFrame='after-red';red.attributes.slot=2;tile.Position='after-blue';after()
assert(copied=='doll-json' and report.before.boardFound and report.after.boardFound and report.before.guiFound)
local function find(rows,name) for _,row in ipairs(rows) do if row.name==name then return row end end end
assert(find(report.before.board,'Red').CFrame=='start-red' and find(report.after.board,'Red').CFrame=='after-red')
assert(find(report.before.board,'Red').attributes.slot=='1' and find(report.after.board,'Red').attributes.slot=='2')
assert(find(report.before.gui,'Blue').Position=='start-blue' and find(report.after.gui,'Blue').Position=='after-blue')
assert(not find(report.before.gui,'SafeLockUI') and not find(report.before.gui,'Code') and not find(report.before.gui,'ChatFrame'))
setclipboard=nil;after();assert(notifications[#notifications]:find('console',1,true))
print('DOLL_BEFORE_AFTER_SNAPSHOT_CLIPBOARD_NO_SAFE_SPY_OK')
'''
(OUT/'test_doll_snapshots.luau').write_text(pre+code+post,encoding='utf-8')
