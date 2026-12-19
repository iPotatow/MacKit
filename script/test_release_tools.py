#!/usr/bin/env python3
"""Verify bundle link handling and packaging arguments."""
import importlib.util
import subprocess
import tempfile
from pathlib import Path

subprocess.run(['python3', 'script/test_package_app.py'], check=True)

def module(name):
    spec = importlib.util.spec_from_file_location(name, Path('script') / (name + '.py'))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod

links = module('verify_bundle_links')
with tempfile.TemporaryDirectory() as folder:
    root = Path(folder) / 'App'; root.mkdir()
    (root / 'version').mkdir(); (root / 'current').symlink_to('version')
    links.verify(root)
    (root / 'bad').symlink_to(Path(folder))
    try: links.verify(root)
    except ValueError: pass
    else: raise AssertionError('escaping link accepted')
    (root / 'bad').unlink(); (root / 'bad').symlink_to('missing')
    try: links.verify(root)
    except FileNotFoundError: pass
    else: raise AssertionError('broken link accepted')

