"""Collect only deliberately named screenshots from successful, isolated UI tests."""
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

languages = ('zh-Hans', 'zh-Hant', 'en', 'ja', 'de', 'es')
store = {f'store-{lang}-{view}' for lang in languages for view in ('01-log', '02-sample', '03-pairs', '04-pdf')}
metrics = {f'review-{lang}-metric' for lang in languages}
compact = {f'qa-{lang}-{view}' for lang in ('de', 'es') for view in ('decimal', 'health')}
compact |= {'qa-de-pdf-filter', 'qa-de-csv-filter', 'qa-weekly-lock-zh-Hant-large-text', 'qa-sample-zh-Hant-large-text', 'qa-pairing-zh-Hant-large-text'}
weekly = {'qa-weekly-lock-zh-Hans', 'qa-sample-mmolL-zh-Hans', 'qa-sample-mgdL-zh-Hans',
          'qa-sample-offline-en', 'qa-personal-weekly-report', 'qa-personal-weekly-share'}
prices = {f'pricing-{lang}-{view}' for lang in ('zh-Hans', 'ja', 'de', 'es') for view in ('plans', 'quarter', 'lifetime')}
statuses = {f'status-{lang}-{view}' for lang in ('ja', 'de', 'es') for view in ('both', 'lifetime')}
store_only = '--store-only' in sys.argv
if store_only:
    sys.argv.remove('--store-only')
if len(sys.argv) < 3:
    sys.exit('Usage: python3 CollectScreens.py [--store-only] <output directory> <phone.xcresult> [<compact.xcresult> <weekly.xcresult>]')
output = Path(sys.argv[1])
review = output / '验收截图'
output.mkdir(parents=True, exist_ok=True)
pricing = output / '价格复验'
with tempfile.TemporaryDirectory(dir=output) as scratch:
    selected = {}
    for index, path in enumerate(sys.argv[2:]):
        summary = json.loads(subprocess.check_output(['xcrun', 'xcresulttool', 'get', 'test-results', 'summary', '--path', path]))
        if summary['result'] != 'Passed' or summary['failedTests'] or not summary['passedTests'] or summary['skippedTests']:
            sys.exit(f'Not a successful test run: {path}')
        folder = Path(scratch) / str(index)
        subprocess.run(['xcrun', 'xcresulttool', 'export', 'attachments', '--path', path, '--output-path', str(folder),
                        '--filter', '*.png'], check=True, stdout=subprocess.DEVNULL)
        for test in json.loads((folder / 'manifest.json').read_text()):
            for item in test['attachments']:
                label = item['suggestedHumanReadableName'].split('_')[0]
                if label not in store | metrics | compact | weekly | prices | statuses or item['isAssociatedWithFailure']:
                    continue
                if store_only and label not in store:
                    continue
                file = item['exportedFileName']
                if label in selected or not re.fullmatch(r'[A-Fa-f0-9-]+\.png', file):
                    sys.exit(f'Ambiguous screenshot: {label}')
                selected[label] = folder / file
    missing = (store if store_only else store | metrics) - selected.keys()
    for optional in (compact, weekly, prices, statuses):
        if optional & selected.keys():
            missing |= optional - selected.keys()
    if missing:
        sys.exit(f'Missing screenshots: {sorted(missing)}')
    for destination, labels in [(output, store), (review, metrics | compact | weekly), (pricing, prices | statuses)]:
        names = labels & selected.keys()
        if names:
            destination.mkdir(exist_ok=True)
            for label in names:
                shutil.copyfile(selected[label], destination / (label + '.png'))
            print(f'{len(names)} screenshots in {destination}')
