"""Deterministic dependency-free Xcode project generator. Run from any directory."""
from pathlib import Path
import hashlib
import json
import subprocess
root=Path(__file__).resolve().parents[1]/'apps/ios'
out=root/'USCISTracker.xcodeproj'; out.mkdir(exist_ok=True)
# Retain developer signing and any existing per-configuration build settings.
existing = {}
project_file = out/'project.pbxproj'
if project_file.exists():
 result = subprocess.run(['plutil', '-convert', 'json', '-o', '-', str(project_file)], capture_output=True, text=True, check=True)
 existing = json.loads(result.stdout)['objects']
previous_settings = {}
for target_object in existing.values():
 if target_object.get('isa') == 'PBXNativeTarget' and target_object.get('name') == 'USCISTracker':
  config_list = existing[target_object['buildConfigurationList']]
  for key in config_list['buildConfigurations']:
   value = existing[key]
   previous_settings[value['name']] = value['buildSettings']
def plist(value):
 if isinstance(value, dict): return '{' + ''.join(json.dumps(k)+' = '+plist(v)+';' for k,v in sorted(value.items())) + '}'
 if isinstance(value, list): return '('+','.join(plist(v) for v in value)+')'
 return json.dumps(str(value))
objects={}
def ident(s):return hashlib.sha1(s.encode()).hexdigest()[:24].upper()
def add(key,body):objects[ident(key)]=body;return ident(key)
files=[];sources=[];resources=[]
for p in sorted((root/'USCISTracker').rglob('*')):
 # A non-deleting copy may retain the pre-split UI file. Preserve it on disk,
 # but never compile it alongside the replacement feature modules.
 if p == root/'USCISTracker/Features/Views.swift' and (root/'USCISTracker/Features/Root.swift').exists():
  print('Ignoring retired Features/Views.swift; split feature modules are active.')
  continue
 # Native builds package localization only, never test/demo JSON snapshots.
 if p.suffix not in ['.swift','.lproj']:continue
 rel=p.relative_to(root).as_posix();kind='sourcecode.swift' if p.suffix=='.swift' else 'text.json' if p.suffix=='.json' else 'folder'
 f=add(rel,'{isa = PBXFileReference; lastKnownFileType = '+kind+'; path = "'+rel+'"; sourceTree = SOURCE_ROOT;}');files.append(f)
 b=add(rel+'build','{isa = PBXBuildFile; fileRef = '+f+';}');(sources if p.suffix=='.swift' else resources).append(b)
# One sanitized snapshot contract is compiled by the app and WidgetKit extension.
for p in sorted((root/'Shared').glob('*.swift')):
 rel=p.relative_to(root).as_posix()
 ref=add(rel, '{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "'+rel+'"; sourceTree = SOURCE_ROOT;}');files.append(ref)
 sources.append(add(rel+'build', '{isa = PBXBuildFile; fileRef = '+ref+';}'))
product=add('product','{isa = PBXFileReference; explicitFileType = wrapper.application; path = USCISTracker.app; sourceTree = BUILT_PRODUCTS_DIR;}')
group=add('group','{isa = PBXGroup; children = ('+','.join(files+[product])+'); sourceTree = "<group>";}')
sp=add('sources','{isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = ('+','.join(sources)+'); runOnlyForDeploymentPostprocessing = 0;}')
rp=add('resources','{isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = ('+','.join(resources)+'); runOnlyForDeploymentPostprocessing = 0;}')
configs=[]
for name in ['Debug','Release']:
 settings = dict(ALWAYS_SEARCH_USER_PATHS='NO', SDKROOT='iphoneos', IPHONEOS_DEPLOYMENT_TARGET='26.0', SWIFT_VERSION='6.0', TARGETED_DEVICE_FAMILY='1,2', PRODUCT_BUNDLE_IDENTIFIER='app.uscistracker.native', PRODUCT_NAME='$(TARGET_NAME)', GENERATE_INFOPLIST_FILE='YES', INFOPLIST_KEY_UIApplicationSceneManifest_Generation='YES', INFOPLIST_KEY_UILaunchScreen_Generation='YES', CODE_SIGN_STYLE='Automatic', SWIFT_STRICT_CONCURRENCY='complete', SWIFT_OPTIMIZATION_LEVEL='-Onone' if name=='Debug' else '-O')
 settings.update(previous_settings.get(name, {}))
 settings.setdefault('CURRENT_PROJECT_VERSION','1'); settings.setdefault('MARKETING_VERSION','0.4')
 settings.update(CODE_SIGN_ENTITLEMENTS='USCISTracker/USCISTracker.entitlements', INFOPLIST_FILE='USCISTracker/Info.plist')
 settings = plist(settings)[1:-1]
 configs.append(add(name,'{isa = XCBuildConfiguration; buildSettings = {'+settings+'}; name = '+name+';}'))
cl=add('configs','{isa = XCConfigurationList; buildConfigurations = ('+','.join(configs)+'); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;}')
target=add('target','{isa = PBXNativeTarget; buildConfigurationList = '+cl+'; buildPhases = ('+sp+','+rp+'); buildRules = (); dependencies = (); name = USCISTracker; productName = USCISTracker; productReference = '+product+'; productType = "com.apple.product-type.application";}')
# An explicitly separate bundle/target uses synthetic inspection data only.
inspection_files=[]
for rel, kind in [('Tests/UIInspection/InspectionBootstrap.swift', 'sourcecode.swift')]:
 ref=add('inspection-'+rel, '{isa = PBXFileReference; lastKnownFileType = '+kind+'; path = "'+rel+'"; sourceTree = SOURCE_ROOT;}')
 inspection_files.append(ref)
 build=add('inspection-build-'+rel, '{isa = PBXBuildFile; fileRef = '+ref+';}')
 if kind=='sourcecode.swift': inspection_source=build
 else: inspection_resource=build
inspection_group=add('inspection-group','{isa = PBXGroup; name = "UI Inspection (Simulator only)"; children = ('+','.join(inspection_files)+'); sourceTree = "<group>";}')
objects[group]=objects[group].replace('children = (','children = ('+inspection_group+',')
inspection_product=add('inspection-product','{isa = PBXFileReference; explicitFileType = wrapper.application; path = USCISUIInspection.app; sourceTree = BUILT_PRODUCTS_DIR;}')
inspection_sources=add('inspection-sources','{isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = ('+','.join(sources+[inspection_source])+'); runOnlyForDeploymentPostprocessing = 0;}')
inspection_resources=add('inspection-resources','{isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = ('+','.join(resources)+'); runOnlyForDeploymentPostprocessing = 0;}')
inspection_configs=[]
for name in ['Debug','Release']:
 settings=dict(SDKROOT='iphonesimulator', SUPPORTED_PLATFORMS='iphonesimulator', IPHONEOS_DEPLOYMENT_TARGET='26.0', SWIFT_VERSION='6.0', TARGETED_DEVICE_FAMILY='1,2', PRODUCT_BUNDLE_IDENTIFIER='app.uscistracker.uiinspection', PRODUCT_NAME='USCISUIInspection', GENERATE_INFOPLIST_FILE='YES', INFOPLIST_KEY_CFBundleDisplayName='USCIS UI Inspection', INFOPLIST_KEY_UIApplicationSceneManifest_Generation='YES', INFOPLIST_KEY_UILaunchScreen_Generation='YES', CODE_SIGNING_ALLOWED='NO', SWIFT_STRICT_CONCURRENCY='complete', SWIFT_OPTIMIZATION_LEVEL='-Onone', SWIFT_ACTIVE_COMPILATION_CONDITIONS='UI_INSPECTION')
 inspection_configs.append(add('inspection-'+name,'{isa = XCBuildConfiguration; buildSettings = '+plist(settings)+'; name = '+name+';}'))
inspection_cl=add('inspection-configs','{isa = XCConfigurationList; buildConfigurations = ('+','.join(inspection_configs)+'); defaultConfigurationIsVisible = 0; defaultConfigurationName = Debug;}')
inspection_target=add('inspection-target','{isa = PBXNativeTarget; buildConfigurationList = '+inspection_cl+'; buildPhases = ('+inspection_sources+','+inspection_resources+'); buildRules = (); dependencies = (); name = USCISUIInspection; productName = USCISUIInspection; productReference = '+inspection_product+'; productType = "com.apple.product-type.application";}')
# Real system-configured WidgetKit extension, embedded only in the normal app.
widget_refs=[]; widget_builds=[]
for p in list(sorted((root/'WidgetExtension').glob('*.swift'))) + list(sorted((root/'Shared').glob('*.swift'))):
 rel=p.relative_to(root).as_posix()
 ref=ident(rel) if ident(rel) in objects else add(rel, '{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "'+rel+'"; sourceTree = SOURCE_ROOT;}')
 if rel.startswith("WidgetExtension/"): widget_refs.append(ref)
 widget_builds.append(add('widget-build-'+rel, '{isa = PBXBuildFile; fileRef = '+ref+';}'))
widget_product=add('widget-product', '{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; path = CaseWidgets.appex; sourceTree = BUILT_PRODUCTS_DIR;}')
widget_group=add('widget-group', '{isa = PBXGroup; name = "WidgetKit Extension"; children = ('+','.join(widget_refs+[widget_product])+'); sourceTree = "<group>";}')
objects[group]=objects[group].replace('children = (', 'children = ('+widget_group+',')
widget_sources=add('widget-sources', '{isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = ('+','.join(widget_builds)+'); runOnlyForDeploymentPostprocessing = 0;}')
widget_resources=add('widget-resources', '{isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = ('+','.join(resources)+'); runOnlyForDeploymentPostprocessing = 0;}')
widget_configs=[]
for name in ['Debug','Release']:
 inherited=previous_settings.get(name, {})
 settings=dict(CURRENT_PROJECT_VERSION='1', MARKETING_VERSION='0.4', SDKROOT='iphoneos', SUPPORTED_PLATFORMS='iphoneos iphonesimulator', IPHONEOS_DEPLOYMENT_TARGET='26.0', SWIFT_VERSION='6.0', TARGETED_DEVICE_FAMILY='1,2', PRODUCT_BUNDLE_IDENTIFIER=inherited.get('PRODUCT_BUNDLE_IDENTIFIER','app.uscistracker.native')+'.widgets', PRODUCT_NAME='CaseWidgets', GENERATE_INFOPLIST_FILE='YES', INFOPLIST_FILE='WidgetExtension/Info.plist', INFOPLIST_KEY_CFBundleDisplayName='Case Progress', CODE_SIGN_STYLE='Automatic', CODE_SIGN_ENTITLEMENTS='WidgetExtension/WidgetExtension.entitlements', APPLICATION_EXTENSION_API_ONLY='YES', SKIP_INSTALL='YES', SWIFT_STRICT_CONCURRENCY='complete', SWIFT_OPTIMIZATION_LEVEL='-Onone' if name=='Debug' else '-O')
 for key in ['DEVELOPMENT_TEAM','CURRENT_PROJECT_VERSION','MARKETING_VERSION']:
  if key in inherited:settings[key]=inherited[key]
 widget_configs.append(add('widget-'+name, '{isa = XCBuildConfiguration; buildSettings = '+plist(settings)+'; name = '+name+';}'))
widget_cl=add('widget-configs', '{isa = XCConfigurationList; buildConfigurations = ('+','.join(widget_configs)+'); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;}')
widget_target=add('widget-target', '{isa = PBXNativeTarget; buildConfigurationList = '+widget_cl+'; buildPhases = ('+widget_sources+','+widget_resources+'); buildRules = (); dependencies = (); name = CaseWidgets; productName = CaseWidgets; productReference = '+widget_product+'; productType = "com.apple.product-type.app-extension";}')
proxy=add('widget-proxy', '{isa = PBXContainerItemProxy; containerPortal = '+ident('project')+'; proxyType = 1; remoteGlobalIDString = '+widget_target+'; remoteInfo = CaseWidgets;}')
dependency=add('widget-dependency', '{isa = PBXTargetDependency; target = '+widget_target+'; targetProxy = '+proxy+';}')
embed_file=add('widget-embed-build', '{isa = PBXBuildFile; fileRef = '+widget_product+'; settings = {ATTRIBUTES = (RemoveHeadersOnCopy);};}')
embed_phase=add('widget-embed', '{isa = PBXCopyFilesBuildPhase; buildActionMask = 2147483647; dstPath = ""; dstSubfolderSpec = 13; files = ('+embed_file+'); name = "Embed App Extensions"; runOnlyForDeploymentPostprocessing = 0;}')
objects[target]=objects[target].replace('dependencies = ();', 'dependencies = ('+dependency+');').replace('buildPhases = ('+sp+','+rp+');', 'buildPhases = ('+sp+','+rp+','+embed_phase+');')
project=add('project','{isa = PBXProject; attributes = {LastUpgradeCheck = 2700;}; buildConfigurationList = '+cl+'; compatibilityVersion = "Xcode 14.0"; developmentRegion = en; knownRegions = (en, "zh-Hans", Base); mainGroup = '+group+'; targets = ('+target+','+inspection_target+','+widget_target+'); projectDirPath = ""; projectRoot = "";}')
(out/'project.pbxproj').write_text('// !$*UTF8*$!\n{archiveVersion = 1; classes = {}; objectVersion = 56; objects = {\n'+'\n'.join(k+' = '+v+';' for k,v in objects.items())+'\n}; rootObject = '+project+';}')
print(out)

schemes=out/'xcshareddata/xcschemes'; schemes.mkdir(parents=True, exist_ok=True)
(schemes/'USCISUIInspection.xcscheme').write_text('''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2700" version="1.3">
 <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForRunning="YES" buildForTesting="YES" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="YES"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="'''+inspection_target+'''" BuildableName="USCISUIInspection.app" BlueprintName="USCISUIInspection" ReferencedContainer="container:USCISTracker.xcodeproj"/></BuildActionEntry></BuildActionEntries></BuildAction>
 <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="'''+inspection_target+'''" BuildableName="USCISUIInspection.app" BlueprintName="USCISUIInspection" ReferencedContainer="container:USCISTracker.xcodeproj"/></BuildableProductRunnable><EnvironmentVariables><EnvironmentVariable key="UI_INSPECTION_AUTOTOUR" value="1" isEnabled="NO"/></EnvironmentVariables></LaunchAction>
</Scheme>
''')
