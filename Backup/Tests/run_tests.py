#!/usr/bin/env python3
"""Portable mock regression suite; never contacts Roblox or GitHub."""
import os, shutil, subprocess, sys, tempfile
from pathlib import Path
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
interpreter=os.environ.get('LUAU_BIN') or shutil.which('luau')
compiler=os.environ.get('LUAU_COMPILE') or shutil.which('luau-compile')
if not interpreter: sys.exit('Cần luau trong PATH hoặc biến LUAU_BIN trỏ đến Luau CLI.')
cases=[('build_demo_init_test.py','test_demo_init.luau'),('test_safe_current_builder.py','test_safe_current.luau'),('test_doll_snapshots_builder.py','test_doll_snapshots.luau'),('test_enemy_scope_builder.py','test_enemy_scope.luau'),('test_farm_pending_builder.py','test_farm_pending.luau'),('test_tana_multi_zeni_builder.py','test_tana_multi_zeni.luau'),('test_farm_search_all_builder.py','test_farm_search_all.luau'),('test_farm_search_fire_builder.py','test_farm_search_fire.luau'),('test_level7_onsen_builder.py','test_level7_onsen.luau'),('test_level7_dial_clipboard_builder.py','test_level7_dial_clipboard.luau'),('test_level8_kid_memory_builder.py','test_level8_kid_memory.luau')]
if compiler:
 for opt in ('-O0','-O1'):
  subprocess.run([compiler,opt,str(ROOT/'PetapetaDemo.lua')],check=True,stdout=subprocess.DEVNULL)
  print('PASS compile',opt,flush=True)
with tempfile.TemporaryDirectory(prefix='petapeta-tests-') as out:
 env=os.environ.copy();env['PETAPETA_TEST_OUTPUT']=out
 for builder,result in cases:
  subprocess.run([sys.executable,str(HERE/builder)],check=True,env=env)
  subprocess.run([interpreter,str(Path(out)/result)],check=True,env=env)
print('ALL CURRENT MOCK TESTS PASS; not tested in Roblox.')
