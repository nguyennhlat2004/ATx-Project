import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8')
a=s.index('    local function farmZeniNode(object)');b=s.index('    local function trackFarmSlidePrompt',a);tracking=s[a:b]
a=s.index('    local function farmPromptIn(object, named)');b=s.index('    local function farmEnemyNear(position)',a);farm=s[a:b]
pre=r'''
local mt={};mt.__index=function(t,k) if k=='Magnitude' then return math.sqrt(t.X*t.X+t.Y*t.Y+t.Z*t.Z) end end
mt.__sub=function(a,b) return setmetatable({X=a.X-b.X,Y=a.Y-b.Y,Z=a.Z-b.Z},mt) end
local function vec(x) return setmetatable({X=x,Y=0,Z=0},mt) end
local node={}
function node:IsA(c) return self.ClassName==c end
function node:GetChildren() return self.children end
function node:GetDescendants() local all={};local function scan(o) for _,v in ipairs(o.children) do if v.Parent==o then table.insert(all,v);scan(v) end end end;scan(self);return all end
function node:FindFirstChild(name,recursive) for _,v in ipairs(recursive and self:GetDescendants() or self:GetChildren()) do if v.Parent and v.Name==name then return v end end end
function node:FindFirstChildWhichIsA(c,recursive) for _,v in ipairs(recursive and self:GetDescendants() or self:GetChildren()) do if v.Parent and v:IsA(c) then return v end end end
function node:IsDescendantOf(o) local p=self.Parent;while p do if p==o then return true end;p=p.Parent end;return false end
local function new(c,n,parent) local o=setmetatable({ClassName=c,Name=n,Parent=parent,children={}}, {__index=node});if parent then table.insert(parent.children,o) end;return o end
local world=new('Folder','World');local mapFolder=new('Folder','Rooms',world);local itemFolder=new('Folder','SpawnedItems',world)
local shelf=new('Model','Shelf',mapFolder);local drawer=new('Model','tana1',shelf)
local point=new('Part','InteractPoint',drawer);local slide=new('ProximityPrompt','slidePrompt',point);slide.ActionText='Search';slide.Enabled=true;slide.position=vec(10)
local function zeni(n,parent,x)
 local item=new('Model',n,parent);local point=new('Part','InteractPoint',item);local p=new('ProximityPrompt','ItemInteractP',point)
 p.ActionText='Pick up';p.Enabled=true;p.position=vec(x);return item,p
end
local first,p1=zeni('Zeni_3',drawer,1);local second,p2=zeni('Zeni_3',drawer,2)
local enemies={};local enemyApi={getEnemyPart=function() return nil end}
local farmMapZeni={};local farmDrawerZeni={};local farmZeniDrawerOwners={};local farmSlidePrompts={};local farmZeniPromptCache={}
local farmSpawnedZeni={};local farmShelves={[shelf]=true};local farmZabutons={};local farmZabutonRescanStarted={};local farmZabutonRescans={}
local farmVisited={};local farmBlocked={};local farmAttempts={};local farmApi={completeText={}}
local now=0;local os={clock=function() return now end}
local function promptPosition(p) return p.position end
local function findPosition() return nil end
'''
post=r'''
local root={Position=vec(0)}
-- Missing DescendantAdded/cache entries: discover both items directly and open the drawer.
local jobs=farmJobs(root);assert(#jobs==1 and jobs[1].category==2 and jobs[1].object==drawer)
assert(farmDrawerZeni[drawer][first] and farmDrawerZeni[drawer][second])
-- Once opened, both distinct same-name Zeni are queued immediately, exactly once.
slide.ActionText='Restore';jobs=farmJobs(root)
local seen={};for _,job in ipairs(jobs) do assert(job.category==1 and job.fromDrawer);assert(not seen[job.object]);seen[job.object]=true end
assert(#jobs==2 and seen[first] and seen[second])
-- One picked/removed does not cause the remaining Zeni to be skipped.
first.Parent=nil;now=.3;jobs=farmJobs(root);assert(#jobs==1 and jobs[1].object==second)
-- A temporarily disabled prompt is not fired. A newly streamed object is still found.
p2.Enabled=false;local third,p3=zeni('Zeni_3',drawer,3);now=.6;jobs=farmJobs(root);assert(#jobs==1 and jobs[1].object==third)
-- Already indexed globally but missing drawer ownership is repaired too.
local fourth,p4=zeni('Zeni_3',drawer,4);farmMapZeni[fourth]=true;farmZeniDrawerOwners[fourth]={};now=.9;jobs=farmJobs(root)
assert(farmDrawerZeni[drawer][fourth] and farmZeniDrawerOwners[fourth][1]==drawer)
local found={};for _,j in ipairs(jobs) do found[j.object]=true end;assert(found[third] and found[fourth] and not found[second])
-- Never pick Chabudai contents even if a stale cache has them.
local chabudai=new('Model','Chabudai',drawer);local excluded=zeni('Zeni_3',chabudai,5);farmMapZeni[excluded]=true;farmDrawerZeni[drawer][excluded]=true
now=1.2;jobs=farmJobs(root);for _,j in ipairs(jobs) do assert(j.object~=excluded) end
assert(not farmDrawerZeni[drawer][excluded])
-- The disabled prompt becomes eligible again rather than being permanently skipped.
p2.Enabled=true;now=1.5;jobs=farmJobs(root);local restored=false;for _,j in ipairs(jobs) do if j.object==second then restored=true end end;assert(restored)
print('FARM_TANA_MULTIPLE_ZENI_RESCAN_NO_DUPLICATES_OK')
'''
(OUT/'test_tana_multi_zeni.luau').write_text(pre+tracking+farm+post,encoding='utf-8')
