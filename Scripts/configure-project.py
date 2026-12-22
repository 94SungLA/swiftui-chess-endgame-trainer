"""Maintainer helper. The generated Xcode project is checked in."""
from pathlib import Path

app = "ChessEndgameTrainer"
project = Path(app + ".xcodeproj")
scheme_dir = project / "xcshareddata/xcschemes"
scheme_dir.mkdir(parents=True, exist_ok=True)
objects = []

def add(i, body):
    key = f"CE{i:022X}"
    objects.append(f"    {key} = {{ {body} }};")
    return key

def group(path):
    return add(len(objects)+1, f'isa = PBXFileSystemSynchronizedRootGroup; path = {path}; sourceTree = "<group>";')

def configs(settings):
    ids = []
    for name in ["Debug", "Release"]:
        debug = 'ENABLE_TESTABILITY = YES; SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;' if name == "Debug" else "SWIFT_COMPILATION_MODE = wholemodule;"
        ids.append(add(len(objects)+1, f"isa = XCBuildConfiguration; name = {name}; buildSettings = {{ {settings} {debug} }};"))
    return add(len(objects)+1, f"isa = XCConfigurationList; buildConfigurations = ({','.join(ids)}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;")

names = [app, app+"Tests", app+"UITests"]
groups = [group(name) for name in names]
products = []
for index, name in enumerate(names):
    kind, ext = ("wrapper.application", "app") if index == 0 else ("wrapper.cfbundle", "xctest")
    products.append(add(len(objects)+1, f'isa = PBXFileReference; explicitFileType = {kind}; path = {name}.{ext}; sourceTree = BUILT_PRODUCTS_DIR;'))
products_group = add(len(objects)+1, f'isa = PBXGroup; children = ({",".join(products)}); name = Products; sourceTree = "<group>";')
root = add(len(objects)+1, f'isa = PBXGroup; children = ({",".join(groups + [products_group])}); sourceTree = "<group>";')
project_cfg = configs("CLANG_ENABLE_MODULES = YES; IPHONEOS_DEPLOYMENT_TARGET = 17.0; SDKROOT = iphoneos; SWIFT_VERSION = 5.0;")
targets = []
for index, name in enumerate(names):
    phases = [add(len(objects)+1, f"isa = PBX{kind}BuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;") for kind in ["Sources","Frameworks","Resources"]]
    settings = f'GENERATE_INFOPLIST_FILE = YES; PRODUCT_NAME = {name}; PRODUCT_BUNDLE_IDENTIFIER = tw.edu.swiftui.{name.lower()}; TARGETED_DEVICE_FAMILY = "1,2"; CODE_SIGN_STYLE = Automatic;'
    if index == 0:
        settings += ' INFOPLIST_KEY_CFBundleDisplayName = "殘局研究室"; INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES; INFOPLIST_KEY_UILaunchScreen_Generation = YES; INFOPLIST_KEY_UISupportedInterfaceOrientations = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight"; CURRENT_PROJECT_VERSION = 1; MARKETING_VERSION = 1.0; ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;'
    if index == 1:
        settings += f' BUNDLE_LOADER = "$(TEST_HOST)"; TEST_HOST = "$(BUILT_PRODUCTS_DIR)/{app}.app/{app}";'
    if index == 2:
        settings += f' TEST_TARGET_NAME = {app};'
    cfg = configs(settings)
    deps = ""
    if index:
        proxy = add(len(objects)+1, f"isa = PBXContainerItemProxy; containerPortal = PROJECT_ID; proxyType = 1; remoteGlobalIDString = {targets[0]}; remoteInfo = {app};")
        deps = add(len(objects)+1, f"isa = PBXTargetDependency; target = {targets[0]}; targetProxy = {proxy};")
    kind = ["application","bundle.unit-test","bundle.ui-testing"][index]
    targets.append(add(len(objects)+1, f'isa = PBXNativeTarget; name = {name}; productName = {name}; productReference = {products[index]}; productType = "com.apple.product-type.{kind}"; buildConfigurationList = {cfg}; buildPhases = ({",".join(phases)}); buildRules = (); dependencies = ({deps}); fileSystemSynchronizedGroups = ({groups[index]});'))
project_id = add(len(objects)+1, f'isa = PBXProject; attributes = {{BuildIndependentTargetsInParallel = 1; LastUpgradeCheck = 2700; TargetAttributes = {{{targets[1]} = {{ TestTargetID = {targets[0]}; }}; {targets[2]} = {{ TestTargetID = {targets[0]}; }}; }}; }}; buildConfigurationList = {project_cfg}; developmentRegion = "zh-Hant"; knownRegions = ("zh-Hant",Base,en); mainGroup = {root}; preferredProjectObjectVersion = 77; productRefGroup = {products_group}; projectDirPath = ""; projectRoot = ""; targets = ({",".join(targets)});')
content = "\n".join(objects).replace("PROJECT_ID", project_id)
(project/"project.pbxproj").write_text(f"// !$*UTF8*$!\n{{ archiveVersion = 1; classes = {{}}; objectVersion = 77; objects = {{\n{content}\n}}; rootObject = {project_id}; }}\n")

def ref(index):
    ext = "app" if index == 0 else "xctest"
    return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{targets[index]}" BuildableName="{names[index]}.{ext}" BlueprintName="{names[index]}" ReferencedContainer="container:{app}.xcodeproj"/>'

(scheme_dir/(app+".xcscheme")).write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2700" version="1.7">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
    <BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref(0)}</BuildActionEntry></BuildActionEntries>
  </BuildAction>
  <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
    <Testables>{''.join(f'<TestableReference skipped="NO" parallelizable="NO">{ref(i)}</TestableReference>' for i in (1,2))}</Testables>
  </TestAction>
  <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref(0)}</BuildableProductRunnable></LaunchAction>
  <ProfileAction buildConfiguration="Release"><BuildableProductRunnable runnableDebuggingMode="0">{ref(0)}</BuildableProductRunnable></ProfileAction>
  <AnalyzeAction buildConfiguration="Debug"/>
  <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')
