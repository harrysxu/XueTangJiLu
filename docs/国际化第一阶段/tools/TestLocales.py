"""Run unit tests serially with explicit language and region in the test host."""
import argparse
from pathlib import Path
import plistlib
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument('build', type=Path, help='isolated directory containing DerivedData')
parser.add_argument('device', help='dedicated simulator UDID')
parser.add_argument('prefix', help='new result name prefix')
parser.add_argument('languages', nargs='*', help='defaults to all six languages')
args = parser.parse_args()
regions = {'zh-Hans': 'CN', 'zh-Hant': 'TW', 'en': 'US', 'de': 'DE', 'es': 'ES', 'ja': 'JP'}
products = args.build.resolve() / 'DerivedData/Build/Products'
original, = products.glob('XueTangJiLu_*.xctestrun')
failures = []
for language in args.languages or regions:
    region = regions[language]
    invocation = plistlib.loads(original.read_bytes())
    target, = [t for config in invocation['TestConfigurations'] for t in config['TestTargets']
               if t.get('BlueprintName') == 'XueTangJiLuTests']
    target['TestLanguage'] = language
    target['TestRegion'] = region
    target.setdefault('CommandLineArguments', []).extend(['-AppleLanguages', f'({language})', '-AppleLocale', f'{language}_{region}'])
    target.setdefault('EnvironmentVariables', {}).update(XTJL_EXPECT_LANGUAGE=language, XTJL_EXPECT_REGION=region)
    name = args.prefix + '-' + language
    result = args.build / (name + '.xcresult')
    log = args.build / (name + '.log')
    if result.exists() or log.exists():
        parser.error(f'Use a new result name prefix for {name}')
    # __TESTROOT__ resolves from the xctestrun location. Never edit the original.
    with tempfile.NamedTemporaryFile(dir=products, suffix='.xctestrun') as copy, log.open('x') as output:
        plistlib.dump(invocation, copy)
        copy.flush()
        test = subprocess.run(['xcodebuild', 'test-without-building', '-xctestrun', copy.name, '-destination',
                               f'platform=iOS Simulator,id={args.device}', '-jobs', '2', '-parallel-testing-enabled', 'NO',
                               '-resultBundlePath', str(result), '-only-testing:XueTangJiLuTests'],
                              stdout=output, stderr=subprocess.STDOUT)
    verified = test.returncode == 0 and f'L10N-CHECK {language} {region}' in log.read_text()
    print(name, 'PASS' if verified else 'FAIL', log, flush=True)
    if not verified:
        failures.append(name)
if failures:
    raise SystemExit('Check test logs for ' + ', '.join(failures))
