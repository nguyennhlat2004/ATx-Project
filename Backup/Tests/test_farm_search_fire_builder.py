import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8');a=s.index('    local function farmGoAndFire(');b=s.index('    local function farmWaitForConfirmation(',a);fire=s[a:b];a=b;b=s.index('    local function farmOpenContainer(',a);wait=s[a:b]
pre=r'''
local mt={};mt.__index=function(t,k) if k=='Magnitude' then return math.sqrt(t.X*t.X+t.Y*t.Y+t.Z*t.Z) end end
mt.__add=function(a,b) return setmetatable({X=a.X+b.X,Y=a.Y+b.Y,Z=a.Z+b.Z},mt) end
mt.__sub=function(a,b) return setmetatable({X=a.X-b.X,Y=a.Y-b.Y,Z=a.Z-b.Z},mt) end
local Vector3={new=function(x,y,z) return setmetatable({X=x,Y=y,Z=z},mt) end}
local alive,farmEnabled,ropeActive,farmGeneration=true,true,false,1
local mapFolder,farmEvadeAnchor,flyActive,farmFlying,hoverConnection={},nil,false,false,nil
local character={};local humanoid={Health=100,Parent=true};local root={Position=Vector3.new(0,0,0),Parent=true}
function character:FindFirstChildWhichIsA() return humanoid end
function character:FindFirstChild() return root end
local Players={LocalPlayer={Character=character}};local function characterRoot() return character,root end
local prompt={Parent=true,Enabled=true,ActionText='Search',Name='slidePrompt',MaxActivationDistance=5,position=Vector3.new(4,0,0)}
local shelf={Name='Shelf',Parent=true};local drawer={Name='tana1',Parent=shelf}
function drawer:IsA(c) return c=='Model' end
function drawer:GetBoundingBox() return {Position=Vector3.new(4,0,0)} end
local farmApi={promptFlights={}};local calls={}
local function farmSlideState(p) return p.ActionText:lower():match('^%s*(.-)%s*$') end
local function farmHasZeni() error('must not require a Zeni for a drawer') end
local function refreshPaths() end;local function farmEnemyNear() return false end;local function farmSafety() error('unexpected evade') end
local function farmDisableShelf(s) assert(s==shelf) end
local function stopFarmHover() hoverConnection=nil end;local function startFarmHover() hoverConnection=true end
local function teleportTo(target) table.insert(calls,'fly');root.Position=target end
local function promptPosition(p) return p.position end
local function acquireHold() end;local function releaseHold() end
local function backgroundError(e) error(e) end;local function notify(e) error(e) end
local function fireproximityprompt(p) table.insert(calls,'fire');p.ActionText='Restore' end
local task={defer=function(f) f() end}
'''
post=r'''
local fired,_,state=farmGoAndFire(prompt,1,drawer,'search')
assert(fired and state.started and #calls==2 and calls[1]=='fly' and calls[2]=='fire','empty drawer must fly then fire')
print('FARM_EMPTY_TANA_FLIGHT_THEN_FIRE_OK')
'''
waitpre=r'''
local alive,farmEnabled,ropeActive,farmGeneration=true,true,false,1;local mapFolder={};local character={};local Players={LocalPlayer={Character=character}}
local root={Position={}};local function characterRoot() return character,root end
local prompt={Parent=true,Enabled=true,ActionText='Search'};local box={Parent=true};local tableObject={Parent=true,Name='Chabudai'}
local job={object=prompt,prompt=prompt,category=4,searchContainer=tableObject}
local farmApi={completeText={}};local farmVisited,farmBlocked,farmAttempts,farmDrawerScanTimes={},{},{},{}
local clock=0;local os={clock=function() return clock end};local retries={};local stopAfter=nil
local function farmSlideState(p) return p.ActionText:lower():match('^%s*(.-)%s*$') end
local function promptPosition() return nil end;local function refreshPaths() end;local function farmEnemyNear() return false end
local function farmSafety() error('unexpected evade') end;local function farmSlidePrompt() return nil end
local function farmHasZeni() return false end;local function farmScheduleZabutonRescan() end;local function farmCoinFramesChanged() return false end
local function farmGoAndFire() table.insert(retries,clock);return true end
local task={wait=function() clock+=.05;if stopAfter and clock>=stopAfter then farmEnabled=false end end}
'''
waitpost=r'''
-- Disabled before any fire is not a confirmation.
prompt.Enabled=false;stopAfter=.1;assert(not farmWaitForConfirmation(job,1,'search',nil,{started=false}));assert(not farmVisited[tableObject])
-- Once a fire has started, disabled or changed ActionText confirms.
farmEnabled=true;stopAfter=nil;assert(farmWaitForConfirmation(job,1,'search',nil,{started=true}));assert(farmVisited[prompt] and farmVisited[tableObject])
farmVisited={};prompt.Enabled=true;prompt.ActionText='Open';assert(farmWaitForConfirmation(job,1,'search',nil,{started=true}));assert(farmVisited[tableObject])
-- Prompt disappearance after firing retains the container as opened.
farmVisited={};prompt.Parent=nil;assert(farmWaitForConfirmation(job,1,'search',nil,{started=true}));assert(farmVisited[tableObject])
-- Keep retrying the original Search action around every 0.2 seconds.
prompt.Parent=true;prompt.Enabled=true;prompt.ActionText='Search';farmVisited={};retries={};clock=0;farmEnabled=true
stopAfter=.66;assert(not farmWaitForConfirmation(job,1,'search',nil,{started=true}));assert(#retries>=2 and retries[1]>=.2)
print('FARM_SEARCH_CONFIRM_AND_RETRY_OK')
'''
(OUT/'test_farm_search_fire.luau').write_text('do\n'+pre+fire+post+'\nend\n do\n'+waitpre+wait+waitpost+'\nend\n',encoding='utf-8')
