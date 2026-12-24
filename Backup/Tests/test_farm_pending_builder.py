import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8')
a=s.index('            local worked = false\n',s.index('        while alive do\n            local worked = false'));b=s.index('            task.wait(worked and 0 or 0.25)',a);worker=s[a:b]
a=s.index('    local function farmOpenContainer(');b=s.index('    farmApi.jobs = ',a);container=s[a:b]
pre=r'''
local farmEnabled,ropeActive,flyActive,farmGeneration=true,false,false,1
local farmMap,mapFolder=nil,nil;local farmVisited,farmBlocked,farmAttempts={},{},{}
local obj={Parent=true};local prompt={Parent=true,ActionText='Pick up',Enabled=true}
local job={category=1,object=obj,prompt=prompt,outside=true};local snapshot={};local state={started=true}
local jobsCalled,fireCalled,waitCalled=0,0,0;local result=false;local throw=false
local function guarded(fn) fn() end
local function characterRoot() return {},{} end
local function refreshPaths() end
local function clearFarmEvade() end
local function farmRestoreShelves() end
local farmApi={pending=nil,nextOutside=nil,promptFlights={},completeText={},
 safety=function() return true end,
 jobs=function() jobsCalled+=1;return {job} end,
 slideState=function() return 'pick up' end,
 goAndFire=function(_,_,_,_,target) assert(target==obj);fireCalled+=1;return true,snapshot,state end,
 waitForConfirmation=function(j,g,a,s,fs) waitCalled+=1;assert(j==job and s==snapshot and fs==state);if throw then error('injected error') end;return result end,
 openContainer=function() error('unexpected') end}
local function step()
'''
post=r'''
return worked
end
assert(step() and farmApi.pending and jobsCalled==1 and fireCalled==1 and waitCalled==1)
assert(step() and farmApi.pending and jobsCalled==1 and fireCalled==1 and waitCalled==2)
throw=true;local ok=pcall(step);assert(not ok and farmApi.pending and jobsCalled==1)
throw=false;result=true;assert(step() and not farmApi.pending and waitCalled==4)
-- The selected job was not fired twice while waiting.
assert(jobsCalled==1 and fireCalled==1)
'''
containerpre=r'''
local farmApi={};local object={Parent=true};local prompt={Parent=true,Enabled=true};local expected={object=object,prompt=prompt,category=2};local state={started=true};local result=false;local throw=false
local function farmSlideState() return 'search' end
local function farmGoAndFire() return true,nil,state end
local function farmWaitForConfirmation(j,g,a,o,fs) assert(j==expected and fs==state);if throw then error('injected error') end;return result end
'''
containerpost=r'''
assert(not farmOpenContainer(expected,1) and farmApi.pending)
result=true;assert(farmOpenContainer(expected,1) and farmApi.pending==nil)
throw=true;local ok=pcall(farmOpenContainer,expected,1);assert(not ok and farmApi.pending)
print('FARM_PENDING_PRESERVED_ON_UNCONFIRMED_AND_ERROR_OK')
'''
(OUT/'test_farm_pending.luau').write_text(pre+worker+post+'\n do\n'+containerpre+container+containerpost+'\nend\n',encoding='utf-8')
