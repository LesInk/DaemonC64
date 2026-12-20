"""Integration checks: intentional benchmark failures must never return success."""
import argparse
import json
from pathlib import Path
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--acme', type=Path)
    parser.add_argument('--vice', type=Path)
    args = parser.parse_args()
    out = (args.output or ROOT / 'build' / 'stress' / ('harness-checks-' + time.strftime('%Y%m%d-%H%M%S'))).resolve()
    out.mkdir(parents=True, exist_ok=True)
    bad_baseline = out / 'incompatible-baseline.json'
    bad_baseline.write_text(json.dumps({'model': 'ntsc', 'frames': 999, 'warmup': 8, 'scenario_version': 1}))
    checks = (
        ('overload', ['--overload', '--frames', '16', '--warmup', '8']),
        ('long-stall', ['--long-stall', '--frames', '4', '--warmup', '4']),
        ('watchdog', ['--watchdog-seconds', '1']),
        ('scroll-seam', ['--scroll-seam', '--frames', '25', '--warmup', '8']),
        ('erased-ground-item', ['--tier', 'characters', '--erase-loot', '--frames', '25', '--warmup', '8']),
        ('starved-effects', ['--tier', 'characters', '--starve-effects', '--frames', '25', '--warmup', '8']),
        ('anchor-starvation', ['--tier','anchors','--starve-effects','--frames','97']),
        ('point-footprint', ['--tier','sized','--point-collision','--frames','70','--warmup','8']),
        ('frozen-smooth-scroll', ['--tier','sized','--freeze-scroll','--frames','70','--warmup','8']),
        ('repeated-composite-tiles', ['--tier','sized','--composite-art','--repeat-composite','--frames','70','--warmup','8']),
        ('wrong-composite-color', ['--tier','sized','--composite-art','--wrong-composite-color','--frames','70','--warmup','8']),
        ('baseline-mismatch', ['--frames', '8', '--warmup', '8', '--baseline', str(bad_baseline)]),
    )
    summary = []
    for name, flags in checks:
        print(f'Checking {name} failure detection...', flush=True)
        case_out = out / name
        command = [sys.executable, str(ROOT / 'tools' / 'stress.py'), '--output', str(case_out)] + flags
        for option in ('acme', 'vice'):
            if getattr(args, option):
                command += ['--' + option, str(getattr(args, option).resolve())]
        result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
        (out / (name + '.log')).write_text(result.stdout + result.stderr)
        try:
            report = json.loads((case_out / 'ntsc' / 'results.json').read_text())
            passed = result.returncode == 1 and report['pass'] is False
            if name in ('overload', 'long-stall'):
                passed = passed and len(report['scenarios']) == 8 and all(
                    item['missed_frames'] > 0 and not item['pass'] for item in report['scenarios'])
                if name == 'long-stall':
                    passed = passed and all(item['worst_work_cycles'] == 65535 for item in report['scenarios'])
            elif name == 'watchdog':
                passed = passed and 'watchdog' in report.get('error', '').lower() and len(report['scenarios']) < 8
            elif name == 'scroll-seam':
                passed = passed and 'possible scroll seam' in report.get('error', '')
            elif name == 'erased-ground-item':
                passed = passed and ('ground item' in report.get('error', '').lower() or 'g_item_kind' in report.get('error', ''))
            elif name == 'starved-effects':
                passed = passed and ('g_fx_age' in report.get('error', '') or 'g_fx_seen' in report.get('error', ''))
            elif name == 'anchor-starvation':
                passed = passed and 'g_fx_seen_lo' in report.get('error','')
            elif name == 'point-footprint':
                passed = passed and ('sized reference mismatch' in report.get('error','') or 'Footprint occupancy' in report.get('error',''))
            elif name == 'frozen-smooth-scroll':
                passed = passed and 'Vertical camera phase' in report.get('error','')
            elif name == 'repeated-composite-tiles':
                passed = passed and any(message in report.get('error','') for message in (
                    'World layers/pairs mismatch', 'Composite atlas', 'world component matrix differs'))
            elif name == 'wrong-composite-color':
                passed = passed and 'Composite object colors differ' in report.get('error','')
            else:
                passed = passed and 'Baseline configuration differs' in report.get('error', '')
        except (OSError, ValueError, KeyError):
            passed = False
        summary.append({'check': name, 'pass': bool(passed), 'child_exit': result.returncode})
        print(f'{name}: {"PASS (failure correctly rejected)" if passed else "FAIL"}', flush=True)
    final = {'pass': all(item['pass'] for item in summary), 'checks': summary}
    (out / 'results.json').write_text(json.dumps(final, indent=2) + '\n')
    print(f'Harness verification: {out}', flush=True)
    return 0 if final['pass'] else 1


if __name__ == '__main__':
    sys.exit(main())
