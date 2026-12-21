"""Offline preflight for public fields, both screenshot families and the signed iOS archive."""
import argparse
import csv
import hashlib
import json
import plistlib
import re
import struct
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--archive', type=Path)
parser.add_argument('--metadata-only', action='store_true')
args = parser.parse_args()
store = root / '商店资料'
localization = root.parent / '国际化第一阶段'
app_source = root.parents[1] / 'XueTangJiLu/XueTangJiLu'
locales = {'zh-Hans': 'zh-Hans', 'zh-Hant': 'zh-Hant', 'en-US': 'en', 'ja': 'ja', 'de-DE': 'de', 'es-ES': 'es'}
limits = {'name': 30, 'subtitle': 30, 'keywords': 100, 'promotionalText': 170, 'description': 4000, 'whatsNew': 4000}
views = ['01-log', '02-sample', '03-pairs', '04-pdf']
host = 'https://harrysxu.github.io/show-pages/xuetangjilu/'


def require(condition, message):
    if not condition:
        raise SystemExit(message)


require({p.stem for p in store.glob('*.json')} == set(locales), 'Unexpected or missing locale')
require(0 < len((store / 'ReviewNotes.txt').read_text()) <= 4000, 'Invalid reviewer notes')

# One product catalogue, checked against StoreKit IDs and the submission receipt.
receipt = (root / '提审清单.md').read_text()
product_ids = set(re.findall(r'case \w+ = "(com\.xxl\.xuetang\.\w+)"', (app_source / 'Models/IAPProduct.swift').read_text()))
products = {
    'com.xxl.xuetang.monthly': ('1 个月自动续订', 'subscriptions/6759776575'),
    'com.xxl.xuetang.quarterly': ('3 个月自动续订', 'subscriptions/6759776276'),
    'com.xxl.xuetang.yearly': ('1 年自动续订', 'subscriptions/6759769556'),
    'com.xxl.xuetang.lifetime': ('一次购买，不自动续订', 'iaps/6759778173'),
    'Premium': ('订阅组', 'subscription-groups/21952468'),
}
require(product_ids == set(products) - {'Premium'}, 'Check app product IDs')
languages = ('ja', 'de-DE', 'es-ES')
expected = {(locale, product) for locale in languages for product in products}
titles = set()
app_strings = {}
for locale, lang in locales.items():
    path = app_source / 'Resources' / (lang + '.lproj') / 'Localizable.strings'
    app_strings[locale] = json.loads(subprocess.check_output(['plutil', '-convert', 'json', '-o', '-', str(path)]))

with (root / '商品录入清单.csv').open(newline='') as file:
    header, *items = csv.reader(file)
    require(header[-1] == '所属项目送审时状态', 'Expected the submission snapshot column')
    for term, product, locale, app_name, title, body, url, status in items:
        key = locale, product
        require(key in expected, f'Unexpected or duplicate entry {key}')
        expected.remove(key)
        kind, path = products[product]
        require(status == '等待审核' and term == kind, f'Check 2.0 submission snapshot for {key}')
        require(url == 'https://appstoreconnect.apple.com/apps/6759715242/distribution/' + path
                and f']({url})' in receipt, f'Incorrect target for {key}')
        require(app_name == app_strings[locale]['app.name'], f'App name mismatch {key}')
        require(0 < len(title.strip()) <= 30 and (locale, title) not in titles, f'Invalid name {key}')
        titles.add((locale, title))
        if product == 'Premium':
            require(title == app_strings[locale]['subscription.title'] and not body, f'Group label {key}')
        else:
            require(0 < len(body.strip()) <= 45 and not re.search(r'[¥€$]|\d+%', title + body), f'Product copy {key}')
require(not expected, f'Missing localizations: {expected}')
print('PASS 12 product localizations and 3 subscription group names. No live ASC query.')

digests = set()
for locale, lang in locales.items():
    doc = json.loads((store / (locale + '.json')).read_text())
    require(set(doc) == set(limits) | {'supportUrl', 'privacyPolicyUrl'}, f'{locale} fields')
    require(doc['supportUrl'] == host and doc['privacyPolicyUrl'] == host + 'privacy-policy.html', locale)
    require(doc['privacyPolicyUrl'] in doc['description'] and host + 'terms-of-service.html' in doc['description'], locale)
    require(doc['name'] == app_strings[locale]['app.name'], f'{locale} inconsistent name')
    require(f'| {doc["subtitle"]} |' in receipt, f'{locale} subtitle missing in the submission record')
    keywords = [w.strip().casefold() for w in doc['keywords'].split(',')]
    require(all(keywords) and len(set(keywords)) == len(keywords), f'{locale} keywords')
    lengths = {k: len(doc[k].encode() if k == 'keywords' else doc[k].strip()) for k in limits}
    require(all(0 < n <= limits[k] for k, n in lengths.items()), f'{locale} {lengths}')
    print(locale, lengths)
    if args.metadata_only:
        continue
    for device, size in [('iPhone-Medium', (1206, 2622)), ('iPhone', (1320, 2868)), ('iPad', (2064, 2752))]:
        folder = root / device / lang
        require(sorted(p.stem for p in folder.glob('*.png')) == views, f'{folder} missing or extra screenshots')
        for key in views:
            path = folder / (key + '.png')
            data = path.read_bytes()
            require(data[:8] == b'\x89PNG\r\n\x1a\n' and struct.unpack('>IIBB', data[16:26]) == (*size, 8, 2), str(path))
            require(b'tRNS' not in data, f'{path} contains transparency')
            digest = hashlib.sha256(data).hexdigest()
            require(digest not in digests, f'duplicate screenshot {path}')
            digests.add(digest)
if not args.metadata_only:
    variants = list((root / '首图备选').glob('*/*.png'))
    require(len(variants) == 3 and {p.parent.name for p in variants} == {'en', 'zh-Hans', 'zh-Hant'},
            'Unexpected alternate artwork')
    alternate_digests = set()
    for path in variants:
        data = path.read_bytes()
        require(path.name == '01-log.png' and data[:8] == b'\x89PNG\r\n\x1a\n' and
                struct.unpack('>IIBB', data[16:26]) == (1206, 2622, 8, 2) and b'tRNS' not in data, str(path))
        alternate_digests.add(hashlib.sha256(data).hexdigest())
    require(len(alternate_digests) == 3 and digests.isdisjoint(alternate_digests), 'Duplicate first screenshot')
    print('PASS 3 separate local alternatives. They are excluded from release screenshot counts.')
app = args.archive.resolve() / 'Products/Applications/XueTangJiLu.app' if args.archive else None
subprocess.run(['python3', str(localization / 'tools/CheckLocalization.py')] +
               (['--app', str(app)] if app else []), check=True)
if app:
    subprocess.run(['codesign', '--verify', '--deep', '--strict', str(app)], check=True)
    base = 'com.xxl.XueTangJiLu'
    for bundle, identifier in [(app, base), (app / 'PlugIns/XueTangJiLuWidgetExtension.appex', base + '.XueTangJiLuWidget')]:
        info = plistlib.loads((bundle / 'Info.plist').read_bytes())
        require(info['CFBundleIdentifier'] == identifier, str(bundle))
        require(info['CFBundleShortVersionString'] == '2.0' and info['CFBundleVersion'] == '6', identifier)
        require(info['DTPlatformName'] == 'iphoneos' and info['MinimumOSVersion'] == '17.0', identifier)
        if bundle == app:
            require(info['ITSAppUsesNonExemptEncryption'] is False and (app / 'PrivacyInfo.xcprivacy').exists(), identifier)
        binary = subprocess.check_output(['strings', str(bundle / info['CFBundleExecutable'])])
        require(not any(s in binary for s in [b'--report-ui-', b'ReportUITestSupport', b'STOREKIT-LOCAL']), identifier)
    require(not any(p.suffix in ('.md', '.storekit', '.xctest') for p in app.rglob('*')), 'Unexpected test or docs resource')
    print('Local archive verified. This does not check distribution signing or delivery to Apple.')
print(f'PASS {len(locales)} store locales and {len(digests)} release PNGs checked')
