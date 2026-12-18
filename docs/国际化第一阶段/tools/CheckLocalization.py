"""Validate the six source languages, optional app bundle and UI evidence."""
import argparse
from collections import Counter
import json
from pathlib import Path
import re
import struct
import subprocess
import sys

DOC = Path(__file__).resolve().parents[1]
ROOT = DOC.parents[1] / 'XueTangJiLu'
APP = ROOT / 'XueTangJiLu'
WIDGET = ROOT / 'XueTangJiLuWidget'
LANGUAGES = ('en', 'zh-Hans', 'zh-Hant', 'ja', 'de', 'es')
TOKENS = re.compile(r'%%|%(?:\d+\$)?(?:\.\d+)?(?:@|[df])')
parser = argparse.ArgumentParser()
parser.add_argument('--app', type=Path, help='optional path to XueTangJiLu.app')
args = parser.parse_args()
errors = []


def check(condition, issue):
    if not condition:
        errors.append(str(issue))


def read_table(path):
    subprocess.run(['plutil', '-lint', str(path)], check=True, stdout=subprocess.DEVNULL)
    return json.loads(subprocess.check_output(['plutil', '-convert', 'json', '-o', '-', str(path)]))


def source_table(target, lang, filename):
    path = target / 'Resources' / (lang + '.lproj') / filename
    table = read_table(path)
    keys = Counter(re.findall(r'^\s*"([^"\n]+)"\s*=', path.read_text(), re.M))
    check(keys.keys() == table.keys(), f'{path} has unrecognized keys')
    check(all(v == 1 for v in keys.values()), f'{path} duplicates: {[k for k,v in keys.items() if v != 1]}')
    for key, value in table.items():
        check(value.strip() and key != value, f'{path}: empty/untranslated {key}')
        if lang in ('en', 'de', 'es'):
            check(not re.search(r'[\u3400-\u9fff]', value), f'{path}: unexpected Han text {key}')
    return table


def references(target):
    references = set()
    for path in target.rglob('*.swift'):
        code = path.read_text()
        references.update(re.findall(r'(?:\blocalized:\s*|NSLocalizedString\(\s*|LocalizedStringKey\(\s*)"([^"\\]+)"', code))
        # Diagnostics prints opaque container identifiers. Other SwiftUI keys have dotted components.
        if path.name != 'CloudKitDiagnosticsView.swift':
            references.update(re.findall(r'(?:Text|Button|Label|Section|Toggle|navigationTitle|accessibilityLabel)\("([a-zA-Z_]+(?:\.[a-zA-Z0-9_]+)+)"', code))
        check(not re.search(r'\blocalized:\s*"[^"\n]*\\\(', code), f'{path}: string interpolation changes lookup key')
    return references


def verify_tables(target, product):
    names = ['Localizable.strings', 'InfoPlist.strings']
    refs = references(target)
    tables = {}
    for name in names:
        translations = {lang: source_table(target, lang, name) for lang in LANGUAGES}
        english = translations['en']
        if name == 'Localizable.strings':
            check(refs.issubset(english), f'{target.name}: missing static references {sorted(refs - english.keys())}')
        for lang, entries in translations.items():
            key = f'{target.name}/{lang}/{name}'
            check(entries.keys() == english.keys(), f'{key} key delta {sorted(english.keys() ^ entries.keys())}')
            for k in english.keys() & entries.keys():
                check(TOKENS.findall(english[k]) == TOKENS.findall(entries[k]), f'{key}: format mismatch for {k}')
            if product:
                compiled = read_table(product / (lang + '.lproj') / name)
                check(compiled == entries, f'{key}: packaged values differ')
        tables[name] = translations
        print(f'{target.name} {name}: {len(english)} keys × {len(translations)} languages')
    return tables['Localizable.strings'], tables['InfoPlist.strings']


widget = args.app / 'PlugIns/XueTangJiLuWidgetExtension.appex' if args.app else None
if args.app:
    check(not any(args.app.rglob('*.storekit')), 'Test StoreKit configuration in application bundle')
app_text, app_info = verify_tables(APP, args.app)
widget_text, widget_info = verify_tables(WIDGET, widget)
metrics = re.findall(r'case \w+ = "(\w+)"', (APP / 'Models/MetricExplanation.swift').read_text().split('struct MetricExplanation {')[0])
check(len(metrics) == 13, 'Unexpected metric count')
for metric in metrics:
    for field in ['brief', 'meaning', 'title', 'use'] + ([] if metric == 'glucose_distribution' else ['formula']):
        check(f'metric.{metric}.{field}' in app_text['en'], f'Missing metric.{metric}.{field}')
scenes = re.findall(r'return "(meal\.\w+)"', (APP / 'Models/Enums/MealContext.swift').read_text())
notes = ['note.' + word for word in ['exercise', 'stress', 'sick', 'travel', 'snack', 'alcohol']]
check(len(scenes) == 9, 'Unexpected scene count')
for lang in LANGUAGES:
    check(set(app_info[lang]) == {'NSCameraUsageDescription', 'NSHealthShareUsageDescription', 'NSHealthUpdateUsageDescription',
                                   'CFBundleDisplayName'}, f'{lang}: unexpected system keys')
    check(app_info[lang]['CFBundleDisplayName'] == widget_info[lang]['CFBundleDisplayName'], f'{lang}: widget display name')
    for key in scenes + notes + ['app.name']:
        check(app_text[lang].get(key) and app_text[lang].get(key) == widget_text[lang].get(key), f'{lang}: mismatched {key}')
    check(len(app_text[lang]['pdf.csv_header'].split(',')) == 14, f'{lang}: wrong CSV column count')
    check((DOC / '验收截图' / f'review-{lang}-metric.png').is_file(), f'{lang}: missing metric review')

checks = [('pricing', ('zh-Hans', 'ja', 'de', 'es'), ('plans', 'quarter', 'lifetime')),
          ('status', ('ja', 'de', 'es'), ('both', 'lifetime'))]
for prefix, languages, views in checks:
    for lang in languages:
        for view in views:
            proof = DOC / '价格复验' / f'{prefix}-{lang}-{view}.png'
            with proof.open('rb') as image:
                header = image.read(24)
            check(header[:8] == b'\x89PNG\r\n\x1a\n' and struct.unpack('>II', header[16:24]) == (750, 1334),
                  f'{proof}: expected compact iPhone screenshot')
if errors:
    sys.exit('\n'.join(errors))
print('PASS: 13 metric explanations, 14 CSV columns, 6 metric screenshots and 18 StoreKit screenshots.')
