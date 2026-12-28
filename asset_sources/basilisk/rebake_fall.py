"""Rebake only Basilisk Fall while retaining all existing living cells.
Blender -b --python asset_sources/basilisk/rebake_fall.py
Then regenerate exact contact mask and Boss receiver depth.
"""
import importlib.util,sys
from pathlib import Path
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/'snakes'))
spec=importlib.util.spec_from_file_location('basilisk_mesh',HERE/'bake.py')
model=importlib.util.module_from_spec(spec);spec.loader.exec_module(model)
from rebake_falls import replace_fall
replace_fall('basilisk',model.b,HERE,HERE,model.pose)
