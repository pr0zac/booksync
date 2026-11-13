#!/usr/bin/env python3
"""Validate this repository's Xcode object IDs and native source ownership."""
import collections
import json
import pathlib
import re
import subprocess
import sys

project = pathlib.Path(__file__).resolve().parents[1] / 'BookSync.xcodeproj/project.pbxproj'
text = project.read_text()
# Object definitions are two tabs deep; nested TargetAttributes are not definitions.
identifiers = re.findall(r'^\t\t"?([0-9A-F]{24})"?(?:\s*/\*.*?\*/)?\s*=\s*\{', text, re.MULTILINE)
repeated = [key for key, count in collections.Counter(identifiers).items() if count > 1]
if repeated:
    sys.exit('Duplicate Xcode object IDs: ' + ', '.join(repeated))
objects = json.loads(subprocess.check_output(['plutil', '-convert', 'json', '-o', '-', str(project)]))['objects']
for target in objects.values():
    if target.get('isa') != 'PBXNativeTarget' or target.get('name') not in ['BookSync', 'BookSyncTests']:
        continue
    expected = target['name'] + '/'
    for phase_id in target.get('buildPhases', []):
        phase = objects[phase_id]
        if phase.get('isa') != 'PBXSourcesBuildPhase':
            continue
        for build_id in phase.get('files', []):
            reference = objects[objects[build_id]['fileRef']]
            path = reference.get('path', '')
            if reference.get('sourceTree') not in ['SOURCE_ROOT', '<group>'] or not path.startswith(expected):
                sys.exit(f"Unexpected source in {target['name']}: {path}")
            if not (project.parent.parent / path).is_file():
                sys.exit(f'Missing source: {path}')
print('Xcode project IDs and source ownership are valid.')
