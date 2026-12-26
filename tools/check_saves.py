"""Run isolated drive-8 checks. Never attach the interactive save directory."""
import argparse
import json
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def check(model, root, options):
    def run(name, action, content=None):
        target = root / name / model
        drive = target / 'drive8'
        drive.mkdir(parents=True)
        if content is not None:
            (drive / 'cinder05').write_bytes(content)
        cmd = [sys.executable, 'tools/stress.py', '--tier', 'dungeon',
               '--model', model, '--check-save', action, '--watchdog-seconds', '65',
               '--output', str(target.parent), *options]
        # A GTK startup failure occurs before any guest code executes.
        # Retry only that case. Never hide a failed game assertion.
        for attempt in range(3):
            process = subprocess.run(cmd, cwd=ROOT)
            result = json.loads((target/'results.json').read_text())
            if not process.returncode or 'exited during startup' not in result.get('error',''):
                process.check_returncode()
                break
            if attempt == 2:
                process.check_returncode()
        if not result['pass']:
            raise RuntimeError(name)
        return drive / 'cinder05'

    def check_record(data):
        if len(data) != 1282:
            raise ValueError('Wrong record size')
        # Fixed v1 bytes for the seeded write fixture in walk_reference.
        # A round trip alone cannot detect the writer and reader moving
        # the same two fields together and breaking older saves.
        expected = bytes.fromhex(
            'c5 01 01 02 02 04 13 42 ef ff 01 03 01 0a 2b 00 '
            '02 0e 0d 0c 0c 14 64 01 01')
        if data[0x40d:0x426] != expected:
            raise ValueError('Save version or campaign field layout changed')

    data = run('create', 'write').read_bytes()
    check_record(data)
    bad = bytearray(data)
    bad[320] ^= 1
    data = run('overwrite', 'write', bad).read_bytes()
    check_record(data)
    run('restore', 'read', data)
    run('damaged', 'reject', bad)
    run('short', 'reject', data[:850])
    run('missing', 'reject')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--model', choices=['ntsc','pal','both'], default='both')
    parser.add_argument('--acme')
    parser.add_argument('--vice')
    args = parser.parse_args()
    options = []
    for key in ('acme','vice'):
        if getattr(args, key):
            options.extend(['--' + key, getattr(args, key)])
    base = ROOT / 'build'
    base.mkdir(exist_ok=True)
    out = Path(tempfile.mkdtemp(prefix='save-tests-', dir=base))
    print(f'Isolated checks in {out}', flush=True)
    for system in (('ntsc','pal') if args.model == 'both' else (args.model,)):
        check(system, out, options)
    print(f'Save checks passed in {out}')
