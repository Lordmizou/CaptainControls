"""Install the navigation-only source overlay into an existing local Captain repo.
Usage: python Install-Navigation-Fix.py "C:\\path\\to\\CaptainControls"
Never replaces the original patch, menu or LogisticsBridge folder.
"""
from pathlib import Path
import hashlib,re,shutil,sys
here=Path(__file__).resolve().parent
root=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else here
builder=root/'Build-Captain.ps1'
if not builder.is_file(): raise SystemExit('Specify the existing CaptainControls GitHub repository checkout as the argument.')
expected={'CaptainApp.patch':'5ebcb97ba2b182a138ba8b847a7b4268cf4059d7c7d8a05a0cddf15366f3b0a7','captainnav.json':'91a986be97474a4e1f60a1e93b4363f92b5d844a6db448d9ec4c3ac67352c063'}
for name,hashval in expected.items():
 p=root/name
 if not p.is_file(): raise SystemExit('Missing base repository file '+name)
 actual=hashlib.sha256(p.read_bytes().replace(b'\r\n',b'\n')).hexdigest()
 if actual!=hashval: raise SystemExit('Unexpected base '+name+' hash; no files changed. This overlay requires the original 0.5.28.2 patch/menu.')
if not (root/'LogisticsBridge/apply_bridge.py').is_file(): raise SystemExit('Existing LogisticsBridge missing; keep the tested bridge installed.')
s=builder.read_text(encoding='utf-8-sig')
if 'NavigationFix/apply_navigation.py' in s: raise SystemExit('Navigation overlay already referenced by builder. No files changed.')
anchor="    Run 'python' @((Join-Path $root 'LogisticsBridge/apply_bridge.py'), $src)"
if s.count(anchor)!=1: raise SystemExit('Builder bridge invocation differs; no files changed. Use the README manual insertion after the existing bridge call.')
s=s.replace(anchor,anchor+"\n    Run 'python' @((Join-Path $root 'NavigationFix/apply_navigation.py'), $src)",1)
# Preserve the original revision (including loaderfix) and append our marker.
pattern=r"(?m)^\$buildScriptRevision\s*=\s*'([^'\n]+)'\s*$"
if len(re.findall(pattern,s))!=1: raise SystemExit('Unexpected build revision line. No files changed.')
s=re.sub(pattern,lambda m: "$buildScriptRevision = '"+m.group(1)+"-nav0.5.28.3'",s,count=1)
manifest="        logistics_bridge_abi = '1.1'"
if s.count(manifest)!=1: raise SystemExit('Unexpected logistics manifest anchor. No files changed.')
s=s.replace(manifest,manifest+"\n        navigation_revision = '0.5.28.3'",1)
check='    $manifest = [ordered]@{'
if s.count(check)!=1: raise SystemExit('Unexpected manifest location. No files changed.')
s=s.replace(check,"    if (-not $dllText.Contains('captain navigation fix 0.5.28.3 ready')) { throw 'Navigation fix missing in compiled DLL.' }\n"+check,1)
# Check every anchor before copying files; do not overwrite any existing folder.
target=root/'NavigationFix'
source=here/'NavigationFix'
if target.exists() and target.resolve()!=source.resolve(): raise SystemExit('NavigationFix folder already exists. Review it before replacing.')
if not source.is_dir():raise SystemExit('NavigationFix folder missing beside installer.')
if target.resolve()!=source.resolve():shutil.copytree(source,target,ignore=shutil.ignore_patterns('__pycache__'))
# Preserve exact original builder as a local backup, not a workflow input.
backup=builder.with_name('Build-Captain.ps1.pre-nav0.5.28.3.bak')
if not backup.exists():shutil.copy2(builder,backup)
builder.write_text(s,encoding='utf-8',newline='\n')
print('Installed navigation overlay; commit Build-Captain.ps1 and NavigationFix/ only. Do not commit the .bak file.')
