#!/usr/bin/env python3
"""Local static preflight, not a security penetration test or Apple SDK build."""
from pathlib import Path
import re, plistlib, xml.etree.ElementTree as ET
root = Path(__file__).resolve().parents[1]
pbx = (root / 'RepVoice.xcodeproj/project.pbxproj').read_text()
# Cross-reference all 24-character project object identifiers, including comments.
ids = re.findall(r'^\s*([A-F0-9]{24})(?:\s*/\*[^\n]*?\*/)?\s*=\s*\{\s*(?:\n\s*)?isa\s*=', pbx, re.M)
refs = set(re.findall(r'\b[A-F0-9]{24}\b', pbx))
assert len(ids) == len(set(ids)), 'Duplicate PBX object ID'
assert refs <= set(ids), f'Unresolved PBX references: {refs-set(ids)}'
print(f'PASS: {len(ids)} unique Xcode project objects; all object references resolve')
for name in ('RepVoice','RepVoiceTests','RepVoiceUITests','WatchCompanion','RestWidget'):
    assert (root / name).is_dir(), name
for scheme in (root/'RepVoice.xcodeproj/xcshareddata/xcschemes').glob('*.xcscheme'):
    for ref in ET.parse(scheme).iter('BuildableReference'):
        assert ref.attrib['BlueprintIdentifier'] in ids, scheme.name
    print('PASS: shared scheme references:', scheme.stem)
for plist in [*root.glob('OptionalCapabilities/*.plist'),*root.glob('OptionalCapabilities/*.entitlements'),*root.rglob('PrivacyInfo.xcprivacy')]:
    with plist.open('rb') as f: plistlib.load(f)
print('PASS: capability files and privacy manifests parse')
assert 'PRODUCT_BUNDLE_IDENTIFIER = "M2R-Technologies.RepVoice";' in pbx
assert 'CODE_SIGN_ENTITLEMENTS = OptionalCapabilities/RepVoiceHealth.entitlements;' in pbx
assert 'Embed Watch Content' in pbx and 'Embed App Extensions' in pbx
assert 'RepVoiceFull' in pbx and 'NSSupportsLiveActivities = YES' in pbx
assert not (root/'RepVoice/Views/PlanDetail.swift').exists()
assert (root/'.gitignore').exists()
print('PASS: original app identity, optional full Apple target, Watch and widget embedding, .gitignore; no duplicate legacy view')
paths = [p for d in ('RepVoice','WatchCompanion','RestWidget') for p in (root/d).rglob('*.swift')]
checks = {'network client APIs': r'\b(URLSession|NWConnection|NWListener|Alamofire|Firebase)\b',
          'raw media recording APIs': r'\b(AVAudioRecorder|AVCaptureMovieFileOutput|AVAssetWriter)\b',
          'common embedded secret literals': r'(?:-----BEGIN (?:RSA |EC )?PRIVATE KEY-----|sk-[a-zA-Z0-9]{24,}|AKIA[A-Z0-9]{16})',
          'insecure URL literals': r'"http://'}
for title, regex in checks.items():
    hits = [str(p.relative_to(root)) for p in paths if re.search(regex,p.read_text())]
    assert not hits, f'Review {title}: {hits}'
    print('PASS: no obvious',title,'in production Swift source')
print('Static preflight complete; no Apple SDK type-check, hardware, entitlement, or penetration test performed.')
