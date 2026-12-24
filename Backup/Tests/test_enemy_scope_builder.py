import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8')
assert 'local FARM_EVADE_DISTANCE = 30' in s and 'return progress >= FARM_EVADE_DISTANCE' in s
a=s.index('    local enemyApi = {}');b=s.index('    local syncEspTargets',a);code=s[a:b]
pre=r'''
local vmt={};vmt.__index=function(t,k) if k=='Magnitude' then return math.sqrt(t.X*t.X+t.Y*t.Y+t.Z*t.Z) end;return vmt[k] end
vmt.__sub=function(a,b) return setmetatable({X=a.X-b.X,Y=a.Y-b.Y,Z=a.Z-b.Z},vmt) end
vmt.__div=function(a,b) return setmetatable({X=a.X/b,Y=a.Y/b,Z=a.Z/b},vmt) end
function vmt:Dot(other) return self.X*other.X+self.Y*other.Y+self.Z*other.Z end
local function vector(x,y,z) return setmetatable({X=x,Y=y,Z=z},vmt) end
local function typeof(v) return getmetatable(v)==vmt and 'Vector3' or type(v) end
local enemies={};local enemyRootParts={};local enemyMotion={}
local enemy={Parent=true};local part={Parent=enemy,Position=vector(10,0,0),AssemblyLinearVelocity=vector(0,0,0)}
function part:IsA(c) return c=='BasePart' end
function part:IsDescendantOf(o) return o==enemy end
function enemy:FindFirstChild(n) if n=='HumanoidRootPart' then return part end end
function enemy:FindFirstChildWhichIsA() return part end
enemies[enemy]=true
'''
post=r'''
assert(enemyApi.getEnemyPart(enemy)==part and enemyApi.getEnemyPosition(enemy)==part.Position)
assert(enemyApi.enemyNear(vector(0,0,0),60) and not enemyApi.enemyNear(vector(0,0,0),5))
enemyApi.updateEnemyMotion(enemy,1);part.Position=vector(20,0,0);enemyApi.updateEnemyMotion(enemy,2)
assert(enemyApi.getEnemyVelocity(enemy).X==10)
part.Parent=nil;assert(enemyApi.getEnemyPart(enemy)==nil);assert(not enemyApi.enemyNear(vector(0,0,0),60))
print('ENEMY_SCOPE_API_PRESERVES_DISTANCE_AND_MOTION_OK')
'''
(OUT/'test_enemy_scope.luau').write_text(pre+code+post,encoding='utf-8')
