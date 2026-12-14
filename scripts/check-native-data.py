"""Ensure data fixtures cannot leak into native build resources."""
from pathlib import Path
import argparse
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--app', type=Path, help='Optionally inspect an actual built .app bundle')
args = parser.parse_args()
source = ROOT/'apps/ios/USCISTracker'
assert not list(source.rglob('*.json')), 'Native source tree contains a JSON fixture'
assert not (source/'Features/Views.swift').exists(), 'Retired UI file remains'
store = (source/'Infrastructure/Stores.swift').read_text()
assert 'Bundle.main.url(forResource:' not in store and 'forKey: "accounts"' not in store, 'Legacy bootstrap/placeholder loader remains'
project = (ROOT/'apps/ios/USCISTracker.xcodeproj/project.pbxproj').read_text()
assert 'bulletins.json' not in project and 'design/mock' not in project, 'Fixture included in native project'
objects = json.loads(subprocess.run(['plutil', '-convert', 'json', '-o', '-', str(ROOT/'apps/ios/USCISTracker.xcodeproj/project.pbxproj')], capture_output=True, text=True, check=True).stdout)['objects']
main = next(v for v in objects.values() if v.get('isa') == 'PBXNativeTarget' and v.get('name') == 'USCISTracker')
for phase in main['buildPhases']:
    for build in objects[phase].get('files', []):
        path = objects[objects[build]['fileRef']]['path']
        assert 'UIInspection' not in path and 'case-response' not in path, 'Inspection input leaked into normal target'
for config in objects[main['buildConfigurationList']]['buildConfigurations']:
    assert 'UI_INSPECTION' not in str(objects[config]['buildSettings']), 'Inspection flag leaked into normal target'
inspection = next(v for v in objects.values() if v.get('isa') == 'PBXNativeTarget' and v.get('name') == 'USCISUIInspection')
for config in objects[inspection['buildConfigurationList']]['buildConfigurations']:
    settings = objects[config]['buildSettings']
    assert settings['SUPPORTED_PLATFORMS'] == 'iphonesimulator'
    assert settings['PRODUCT_BUNDLE_IDENTIFIER'] != 'app.uscistracker.native'
if args.app:
    assert args.app.is_dir(), 'No built app found'
    for path in args.app.rglob('*'):
        if path.is_file():
            assert path.name not in ['bulletins.json','cases.json','case-response.json'] and not any(v in path.name.lower() for v in ['fixture','mock','demo']), 'Unexpected sample resource: '+str(path)
print('Normal native target excludes inspection data/code; inspection target is a separate Simulator-only bundle')

widget = next(v for v in objects.values() if v.get('isa') == 'PBXNativeTarget' and v.get('name') == 'CaseWidgets')
assert widget['productType'] == 'com.apple.product-type.app-extension'
embed = [objects[p] for p in main['buildPhases'] if objects[p]['isa'] == 'PBXCopyFilesBuildPhase']
assert any(any(objects[b]['fileRef'] == widget['productReference'] for b in p['files']) for p in embed), 'Widget extension is not embedded'
for config in objects[widget['buildConfigurationList']]['buildConfigurations']:
    settings = objects[config]['buildSettings']
    assert settings['CURRENT_PROJECT_VERSION'] and settings['MARKETING_VERSION'], 'Widget version missing'
    assert settings['CODE_SIGN_ENTITLEMENTS'] == 'WidgetExtension/WidgetExtension.entitlements'
widget_code = (ROOT/'apps/ios/WidgetExtension/CaseWidgets.swift').read_text()
assert 'WidgetConfigurationIntent' in widget_code and 'AppIntentConfiguration' in widget_code
assert 'formName' not in widget_code and 'URLSession' not in widget_code
assert '.systemExtraLarge' in widget_code and '.accessoryRectangular' in widget_code
print('WidgetKit extension is embedded, versioned, system-configured and credential-free')

inspection_source = (ROOT/"apps/ios/Tests/UIInspection/InspectionBootstrap.swift").read_text()
assert "TST0000000001" in inspection_source and "Bundle.main.url(forResource:" not in inspection_source, "Inspection must use synthetic data only"
assert "case-response.json" not in project, "Private response resource reference remains"
print("Inspection uses only in-memory synthetic data; private response resources are not packaged")
