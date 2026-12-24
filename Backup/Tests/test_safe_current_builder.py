import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8')
a=s.index('    local function safeInputCircle(lock, index)');b=s.index('    local function safeInputCircleSnapshot(lock, index)',a);code=s[a:b]
assert 'VirtualInputManager' not in code
pre=r'''
local function mk(class,name,parent)
 local o={ClassName=class,Name=name,Parent=parent,Visible=true,Enabled=true,children={},Rotation=0,Position='0',AbsolutePosition={X=20,Y=30},AbsoluteSize={X=50,Y=40}}
 function o:IsA(c) return self.ClassName==c or (c=='GuiObject' and (self.ClassName=='Frame' or self.ClassName=='TextButton' or self.ClassName=='TextLabel' or self.ClassName=='ImageButton' or self.ClassName=='ImageLabel')) or (c=='GuiButton' and (self.ClassName=='TextButton' or self.ClassName=='ImageButton')) end
 function o:FindFirstChild(n,r) for _,v in ipairs(self.children) do if v.Name==n then return v end end;if r then for _,v in ipairs(self:GetDescendants()) do if v.Name==n then return v end end end end
 function o:FindFirstChildWhichIsA(c,r) for _,v in ipairs(r and self:GetDescendants() or self.children) do if v:IsA(c) then return v end end end
 function o:GetDescendants() local all={};local function walk(x) for _,v in ipairs(x.children) do table.insert(all,v);walk(v) end end;walk(self);return all end
 function o:GetFullName() return self.Name end
 if parent then table.insert(parent.children,o) end;return o
end
local gui=mk('PlayerGui','PlayerGui');local lock=mk('Frame','SafeLockUI',gui)
local circle=mk('Frame','Circle1',lock);local label=mk('TextLabel','Letter',circle);label.Text='A';label.TextColor3='white'
local image=mk('ImageButton','Dial',circle);image.Image='one';image.ImageRectOffset='0';image.ImageRectSize='0';image.ImageColor3='white';image.ImageTransparency=0
local left=mk('TextButton','Left',circle);local right=mk('TextButton','Right',circle)
for _,button in ipairs({left,right}) do for _,e in ipairs({'MouseButton1Click','Activated','MouseButton1Down','MouseButton1Up'}) do button[e]={event=e,button=button} end end
local Players={LocalPlayer={FindFirstChild=function(_,n) if n=='PlayerGui' then return gui end end}}
local alive=true;local safeInputClickBackend;local methodCalls=0;local mode='fire'
local function safeInputGui() return lock.Visible and lock or nil end
local function safeInputLog() end
local task={wait=function() end}
local function getconnections(sig)
 if sig.event~='MouseButton1Click' or mode=='signal' or mode=='none' then return {} end
 return {{Enabled=true,Fire=function()
  methodCalls+=1
  if mode=='fire' then label.Text='B'
  elseif mode=='image' then image.Image='two'
  elseif mode=='color' then label.TextColor3='red'
  elseif mode=='control' then right.Position='hover' end
 end,Function=function() if mode=='function' then methodCalls+=1;label.Text='B' end end}}
end
local function firesignal(sig) if mode=='signal' and sig.event=='Activated' then methodCalls+=1;label.Text='B' end end
'''
post=r'''
local function reset(m) mode=m;safeInputPreferred=nil;safeInputClickBackend=nil;methodCalls=0;label.Text='A';label.TextColor3='white';image.Image='one';right.Position='0';lock.Visible=true end
for _,m in ipairs({'fire','image','color','function','signal'}) do
 reset(m);local ok,info=safeInputClick(lock,1,'Right');assert(ok,m..':'..tostring(info and info.error));assert(methodCalls>=1);assert(info.method)
end
reset('control');local ok,info=safeInputClick(lock,1,'Right');assert(not ok and info.error:find('Chưa thấy',1,true))
reset('none');ok,info=safeInputClick(lock,1,'Right');assert(not ok and info.error:find('Chưa thấy',1,true))
reset('fire');lock.Visible=false;ok,info=safeInputClick(lock,1,'Right');assert(not ok)
print('SAFE_CURRENT_NO_VIM_VISUAL_BUTTON_COLOR_AND_FALLBACK_OK')
'''
(OUT/'test_safe_current.luau').write_text(pre+code+post,encoding='utf-8')
