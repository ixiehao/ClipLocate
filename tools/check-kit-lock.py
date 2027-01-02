"""Check the exact Kit revision used by the host and report its release channel."""
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parent.parent
locks = [root / name for name in ('ClipGlanceKit.lock.json', 'NextFramePlayerKit.lock.json') if (root / name).is_file()]
if len(locks) != 1:
    raise SystemExit('Expected exactly one canonical or historical Kit lock.')
lock = json.loads(locks[0].read_text())
resolved = json.loads((root / 'Package.resolved').read_text())
manifest = (root / 'Package.swift').read_text()
revision = re.search(r'let kitRevision = "([0-9a-f]{40})"', manifest)
pins = [pin for pin in resolved['pins'] if pin['identity'] in {'clipglance', 'nextframeplayer'}]
if not revision or len(pins) != 1 or not revision.group(1) == lock['kitCommit'] == pins[0]['state']['revision']:
    raise SystemExit('Kit lock, package manifest and resolved revision must match.')
version = lock['kitVersion']
if version == 'unversioned':
    if 'kitTag' in lock:
        raise SystemExit('An untagged native Kit snapshot must not declare a release tag.')
    print('tagged=false')
    print('reminder=true' if lock.get('updateChannel') == 'native' else 'reminder=false')
elif re.fullmatch(r'\d+\.\d+\.\d+', version) and lock.get('kitTag') == f'Kit-v{version}':
    print('tagged=true')
    print('reminder=true')
else:
    raise SystemExit('Invalid Kit release identity.')
