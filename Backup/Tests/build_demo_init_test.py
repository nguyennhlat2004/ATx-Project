import os
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
TEST_OUTPUT = Path(os.environ.get("PETAPETA_TEST_OUTPUT", "/tmp/petapeta-mock-tests"))
TEST_OUTPUT.mkdir(parents=True, exist_ok=True)
source=open(ROOT / 'PetapetaDemo.lua', encoding='utf-8').read()
pre=r'''
local notices, ids, buttons = {}, {}, {}
local event = { Connect=function(_, callback) return {Disconnect=function() end} end }
local objectMT={}
objectMT.__index=function(t,k)
 if k=='FindFirstChild' or k=='FindFirstChildOfClass' or k=='FindFirstChildWhichIsA' then return function() return nil end end
 if k=='GetChildren' or k=='GetDescendants' then return function() return {} end end
 if k=='GetPropertyChangedSignal' then return function() return event end end
 if k=='IsA' then return function() return false end end
 if k=='Destroy' then return function() end end
 if k=='MouseButton1Click' or k=='MouseButton1Down' or k=='ChildAdded' or k=='ChildRemoved' or k=='DescendantAdded' or k=='DescendantRemoving' then return event end
end
local function obj() return setmetatable({},objectMT) end
local services={Players=obj(),CoreGui=obj(),StarterGui=obj(),Workspace=obj(),Lighting=obj(),HttpService=obj(),RunService=obj(),ReplicatedStorage=obj()}
services.Players.LocalPlayer=obj()
services.RunService.Stepped=event
services.RunService.Heartbeat=event
services.RunService.RenderStepped=event
services.StarterGui.SetCore=function(_,_,n) table.insert(notices,n.Text) end
local elements={}
local Fluent={Options={}}
function elements:AddSection(title) return setmetatable({},{__index=elements}) end
function elements:AddButton(cfg) assert(type(cfg)=='table' and cfg.Title);buttons[cfg.Title]=cfg.Callback;return {} end
function elements:AddInput(id,cfg) assert(type(id)=='string' and cfg.Title); ids[id]=cfg.Callback;local o={Value=cfg.Default or '',OnChanged=function() end,SetValue=function() end};Fluent.Options[id]=o;return o end
local function option(self,id,cfg)
 assert(type(id)=='string' and cfg.Title)
 local o={Value=cfg.Default, OnChanged=function(_,fn) fn(o and o.Value) end,SetValue=function(self,v) self.Value=v;if cfg.Callback then cfg.Callback(v) end end,SetValues=function() end}
 Fluent.Options[id]=o
 if cfg.Callback then cfg.Callback(cfg.Default) end
 return o
end
function elements:AddToggle(id,cfg) return option(self,id,cfg) end
function elements:AddSlider(id,cfg) return option(self,id,cfg) end
function elements:AddDropdown(id,cfg) return option(self,id,cfg) end
local win={AddTab=function() return setmetatable({},{__index=elements}) end,SelectTab=function() end,Minimize=function() end}
function Fluent:CreateWindow() return win end
function Fluent:Notify(n) table.insert(notices,n.Content) end
function Fluent:Destroy() end
local game={GetService=function(_,name) return assert(services[name], 'missing service '..name) end,HttpGet=function() return 'Fluent' end}
local safeMath = setmetatable({}, {__index=function() return function() return {} end end})
local env=setmetatable({
 game=game,loadstring=function() return function() return Fluent end end,
 Color3=safeMath,Vector2=safeMath,Vector3=safeMath,UDim=safeMath,UDim2=safeMath,CFrame=safeMath,
 Instance={new=function() return obj() end},Enum=setmetatable({}, {__index=function() return setmetatable({}, {__index=function(_,key) return key end}) end}),
 task={spawn=function() end,defer=function() end,delay=function() end,wait=function() end},getgenv=function() return {} end
}, {__index=getfenv()})
'''
post=r'''
local chunk,err=loadstring(source)
assert(chunk,err)
setfenv(chunk,env)
local ok,msg=pcall(chunk)
assert(ok,tostring(msg))
for _,n in ipairs(notices) do assert(not tostring(n):find('Không thể khởi tạo'), tostring(n)) end
assert(buttons['Open Safe (Hint Paper)'] and Fluent.Options.Level9ESP)
assert(buttons['Doll: lưu trạng thái trước khi đổi'] and buttons['Doll: sao chép log sau khi đổi'])
assert(not ids.SafeInputCurrent and not buttons['Auto Open Safe (Beta)'] and not Fluent.Options.AutoSafe)
print('FULL_DEMO_INIT_WITH_FLUENT_MOCK_OK')
'''
open(TEST_OUTPUT / 'test_demo_init.luau', 'w', encoding='utf-8').write(pre+'\nlocal source=[===[\n'+source+'\n]===]\n'+post)
