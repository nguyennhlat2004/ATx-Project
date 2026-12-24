import os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];OUT=Path(os.environ.get('PETAPETA_TEST_OUTPUT','/tmp/petapeta-mock-tests'));OUT.mkdir(parents=True,exist_ok=True)
s=(ROOT/'PetapetaDemo.lua').read_text(encoding='utf-8')
a=s.index('    local function farmZeniNode(object)');b=s.index('    local function trackFarmSlidePrompt',a);tracking=s[a:b]
a=s.index('    local function farmPromptIn(object, named)');b=s.index('    local function farmEnemyNear(position)',a);farm=s[a:b]
template=(Path(__file__).parent/'test_tana_multi_zeni_builder.py').read_text(encoding='utf-8');pre=template.split("pre=r'''",1)[1].split("'''\npost=r'''",1)[0]
setup=r'''
-- Replace the earlier fixture with actual Room descendants.
farmShelves={};first.Parent=nil;second.Parent=nil
local room=new('Model','Room',mapFolder);local props=new('Model','Props',room)
local shelf2=new('Model','Shelf',props);local empty=new('Model','tana1',shelf2);farmShelves[shelf2]=true
local ep=new('Part','InteractPoint',empty);local es=new('ProximityPrompt','slidePrompt',ep);es.ActionText='Search';es.Enabled=true;es.position=vec(2)
local closedItem=new('Part','Inside',empty);local nested=new('ProximityPrompt','NestedPrompt',closedItem);nested.ActionText='Search';nested.Enabled=true;nested.position=vec(3)
local hiddenZeni,hp=zeni('Zeni_3',empty,4);trackFarmZeniNode(hiddenZeni,true)
local innerTable=new('Model','Chabudai',empty);local itp=new('Part','InteractPoint',innerTable);local its=new('ProximityPrompt','slidePrompt',itp);its.ActionText='Restore';its.Enabled=true;its.position=vec(4)
local innerZeni,ip=zeni('Zeni_3',innerTable,4);trackFarmZeniNode(innerZeni,true);farmVisited[innerTable]='opened'
local cushion=new('Model','Zabuton',props);farmZabutons[cushion]=true;local zp=new('Part','InteractPoint',cushion);local zs=new('ProximityPrompt','slidePrompt',zp);zs.ActionText='Search';zs.Enabled=true;zs.position=vec(5)
local cushionInside=new('ProximityPrompt','NestedCushion',zp);cushionInside.ActionText='Search';cushionInside.Enabled=true;cushionInside.position=vec(5)
local container=new('Model','Cabinet',props);local cp=new('Part','InteractPoint',container);local general=new('ProximityPrompt','OtherPrompt',cp);general.ActionText='  SeArCh ';general.Enabled=true;general.position=vec(5)
local restore=new('ProximityPrompt','Restored',cp);restore.ActionText='Restore';restore.Enabled=true;restore.position=vec(6)
local disabled=new('ProximityPrompt','Disabled',cp);disabled.ActionText='Search';disabled.Enabled=false;disabled.position=vec(7)
local chabudai=new('Model','Chabudai',props);local tablePoint=new('Part','InteractPoint',chabudai)
local tableSearch=new('ProximityPrompt','slidePrompt',tablePoint);tableSearch.ActionText='Search';tableSearch.Enabled=true;tableSearch.position=vec(8)
local tableZeni,tz=zeni('Zeni_3',chabudai,9);trackFarmZeniNode(tableZeni,true);farmSpawnedZeni[tableZeni]=true
local otherRoom=new('Model','Onsen',mapFolder);local other=new('ProximityPrompt','Other',otherRoom);other.ActionText='Search';other.Enabled=true;other.position=vec(1)
'''
post=r'''
local root={Position=vec(0)}
local function index(jobs) local out={};for _,j in ipairs(jobs) do assert(not out[j.prompt],'duplicate prompt');out[j.prompt]=j end;return out end
local jobs=farmJobs(root);local by=index(jobs)
assert(by[es] and by[es].category==2 and by[es].object==empty,'empty tana must open')
assert(by[general] and by[general].category==4 and by[general].object==general)
assert(by[zs] and by[zs].category==3 and not by[cushionInside])
assert(not by[tableSearch], 'Chabudai Search must be ignored')
assert(not by[restore] and not by[disabled] and not by[other] and not by[nested] and not by[tz] and not by[hp] and not by[ip])
-- Existing prompt changes to Search with no reparenting; picked up on next pass.
restore.ActionText='Search';jobs=farmJobs(root);by=index(jobs);assert(by[restore])
-- A nested prompt becomes eligible only when its Zabuton has opened.
zs.ActionText='Restore';jobs=farmJobs(root);by=index(jobs);assert(not by[zs] and by[cushionInside])
-- A new streamed prompt appears after scan refresh.
local later=new('ProximityPrompt','Later',cp);later.ActionText='Search';later.Enabled=true;later.position=vec(11)
now=.3;jobs=farmJobs(root);by=index(jobs);assert(by[later])
-- Once the drawer is open, its nested Search becomes eligible.
es.ActionText='Restore';jobs=farmJobs(root);by=index(jobs);assert(not by[es] and by[nested] and by[hp] and not by[ip])
-- Ignore Chabudai and its contents even if the table is marked opened.
tableSearch.ActionText='Restore';farmVisited[chabudai]='opened';jobs=farmJobs(root);by=index(jobs);assert(not by[tz] and not by[tableSearch] and not by[ip])
tableSearch.ActionText='Search';local nestedTable=new('ProximityPrompt','NestedSearch',tablePoint);nestedTable.ActionText='Search';nestedTable.Enabled=true;nestedTable.position=vec(8)
local tableShelf=new('Model','Shelf',chabudai);farmShelves[tableShelf]=true;local tableDrawer=new('Model','tana1',tableShelf);local tp=new('Part','InteractPoint',tableDrawer);local ts=new('ProximityPrompt','slidePrompt',tp);ts.ActionText='Search';ts.Enabled=true;ts.position=vec(8)
now=.6;jobs=farmJobs(root);by=index(jobs);assert(not by[tableSearch] and not by[nestedTable] and not by[ts] and not by[tz] and not by[ip])
-- Resetting ActionText to Search must re-open even an already visited empty drawer.
es.ActionText='Search';jobs=farmJobs(root);by=index(jobs);assert(by[es] and by[es].category==2 and not by[nested] and not by[hp] and not by[ip])
print('FARM_ROOM_SEARCH_EMPTY_TANA_IGNORES_CHABUDAI_OK')
'''
(OUT/'test_farm_search_all.luau').write_text(pre+tracking+setup+farm+post,encoding='utf-8')
