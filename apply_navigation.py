"""Apply navigation-only fixes after the current LogisticsBridge overlay.
Exact anchors, no writes until the entire source update has been validated.
"""
from pathlib import Path
import sys
HERE=Path(__file__).resolve().parent
ROOT=Path(sys.argv[1]).resolve()
SRC=ROOT/'plugin'/'src'
changes={}
def get(name):
    p=SRC/name
    if p not in changes: changes[p]=p.read_text(encoding='utf-8-sig')
    return p,changes[p]
def replace(name,old,new):
    p,t=get(name)
    if t.count(old)!=1: raise RuntimeError(f'{name}: expected one anchor; got {t.count(old)}: {old[:130]!r}')
    changes[p]=t.replace(old,new,1)
# Preserve the tested freight bridge, including whatever loader correction is in the repo.
for name in ('logistics_abi.h','captain_logistics_bridge.inc','captain_logistics_page.inc'):
    if not (SRC/name).is_file(): raise RuntimeError('Apply existing LogisticsBridge first; missing '+name)
# 1. Complete monitor bookmark restoration for the map and keep a stable body identity.
replace('ui.cpp','\t\tstd::vector<std::vector<int>> captainFamilies; // selection groups, rebuilt from live map', '''\t\tstd::vector<std::vector<int>> captainFamilies; // selection groups, rebuilt from live map
		std::string mapFocus; // last selected map identity, validated against freshly built links''')
replace('ui.cpp','\t\tif (bodies.empty()) return false; // normal loading/error text and Back link', '''\t\tcur.captainFamilies.clear();
		if (bodies.empty()) return false; // normal loading/error text and Back link''')
replace('ui.cpp','''		const bool initial = cur.captainInitialFocus || cur.sel < 0 || cur.sel >= n+(contacts?1:0);
		g_sel.page = -1;''','''		const bool resuming=cur.resumeSelection;
		RestoreMonitorSelection(cur); // consume bookmark once, including on the special map path
		const auto focus=std::find_if(g_webLinks.begin(),g_webLinks.end(),[&](const auto& link){return !cur.mapFocus.empty() && link.target==cur.mapFocus;});
		const bool foundFocus=focus!=g_webLinks.end();
		if (foundFocus) cur.sel=int(focus-g_webLinks.begin());
		const bool initial = (!foundFocus && !resuming && cur.captainInitialFocus) || cur.sel < 0 || cur.sel >= n+(contacts?1:0);
		g_sel.page = -1;''')
replace('ui.cpp','''		cur.captainInitialFocus=false;
		const bool contactSelected=contacts && cur.sel==n;''','''		cur.captainInitialFocus=false;
		cur.sel=std::clamp(cur.sel,0,int(g_webLinks.size())-1);
		cur.mapFocus=g_webLinks[std::size_t(cur.sel)].target;
		const bool contactSelected=contacts && cur.sel==n;''')
# A loading draw can publish no schematic links; never use a stale family index.
# Up/down switch families; left/right traverse every body, not merely siblings.
for direction,delta in [('Down',1),('Up',-1)]:
    old=f'\t\t\t\tif (st.openedApp == kAppCaptain && CaptainLocal(w) && w.page == "@cc:system-map" && nl && !w.captainFamilies.empty()) {{ w.sel=CaptainFamilies::Step(w.captainFamilies,w.sel,{delta},false); break; }}'
    new=f'''\t\t\t\tif (CaptainLocal(w) && w.page == "@cc:system-map") {{
					if (!nl) return Action::kNone;
					if (!w.captainFamilies.empty()) {{
						w.sel=CaptainFamilies::Step(w.captainFamilies,w.sel,{delta},true);
						if (w.sel<0 || w.sel>=nl) return Action::kNone;
						w.mapFocus=g_webLinks[std::size_t(w.sel)].target;
						break;
					}}
				}}'''
    replace('ui.cpp',old,new)
replace('ui.cpp','''				if (st.openedApp == kAppCaptain && CaptainLocal(w) && w.page == "@cc:system-map") {
					if (!nl || w.captainFamilies.empty()) return Action::kNone;
					w.sel=CaptainFamilies::Step(w.captainFamilies,w.sel,a_key==Key::kRight?1:-1,true);
					break;
				}''','''				if (CaptainLocal(w) && w.page == "@cc:system-map") {
					if (!nl || w.captainFamilies.empty()) return Action::kNone;
					w.sel=CaptainFamilies::Step(w.captainFamilies,w.sel,a_key==Key::kRight?1:-1,false);
					if (w.sel<0 || w.sel>=nl) return Action::kNone;
					w.mapFocus=g_webLinks[std::size_t(w.sel)].target;
					break;
				}''')
replace('ui.cpp','{ "↑↓", "Group" }, { "←→", "Body" }','{ "↑↓", "Planet group" }, { "←→", "All bodies" }')
replace('captain_families.h','''inline int Step(const std::vector<std::vector<int>>& groups,int selected,int direction,bool major) {
 if(groups.empty()) return selected;
 int f=0,m=0; bool found=false;
 for(int i=0;i<int(groups.size())&&!found;++i) for(int j=0;j<int(groups[i].size());++j) if(groups[i][j]==selected) { f=i;m=j;found=true;break; }
 if(!found) return groups.front().front();
 if(major) { const int n=int(groups.size()); return groups[(f+direction+n)%n].front(); }
 const int n=int(groups[f].size()); return groups[f][(m+direction+n)%n];
}''','''inline int Step(const std::vector<std::vector<int>>& groups,int selected,int direction,bool major) {
 std::vector<const std::vector<int>*> valid;
 for(const auto& group:groups) if(!group.empty()) valid.push_back(&group);
 if(valid.empty() || !direction) return selected;
 const int delta=direction>0?1:-1, n=int(valid.size());
 int f=-1,m=-1;
 for(int i=0;i<n && f<0;++i) for(int j=0;j<int(valid[i]->size());++j) if((*valid[i])[j]==selected) {f=i;m=j;break;}
 if(f<0) return valid.front()->front();
 if(major) return valid[(f+delta+n)%n]->front();
 const int next=m+delta;
 if(next>=0 && next<int(valid[f]->size())) return (*valid[f])[next];
 const auto& adjacent=*valid[(f+delta+n)%n];
 return delta>0?adjacent.front():adjacent.back();
}''')
# 2. Bound direct Cruise route supervision to existing checked native APIs.
replace('stats.cpp','#include "captain_cruise_throttle.h"','#include "captain_cruise_throttle.h"\n#include "captain_direct_cruise_policy.h"')
replace('stats.h','\tstd::vector<Web::Block> CaptainCruiseStatus();','''	std::vector<Web::Block> CaptainCruiseStatus();
	std::string CaptainBeginDirectCruise(std::uint32_t body,std::uint32_t ship,std::uint32_t star);
	std::string CaptainPollDirectCruise();
	void CaptainCancelDirectCruise(const std::string& reason);''')
replace('stats.cpp','''		return address + 6 + displacement;
	}
	CaptainCruiseSnapshot CaptainReadCruiseState()''','''		const auto resolved=address+6+displacement;
		return resolved==CaptainBase()+0x5EB086C ? resolved : 0;
	}
	CaptainCruiseSnapshot CaptainReadCruiseState()''')
# Fence each native effect against the original route context/save, not just a fresh snapshot.
replace('stats.h','int CaptainExecuteCruise(std::uint32_t body, std::uint32_t ship, std::uint32_t origin, bool start, std::string& error);','int CaptainExecuteCruise(std::uint32_t body, std::uint32_t ship, std::uint32_t origin, bool start, std::string& error, std::uint64_t expectedContext=0, std::uint64_t expectedSave=0);')
replace('stats.cpp','int CaptainExecuteCruise(std::uint32_t body, std::uint32_t expectedShip, std::uint32_t expectedOrigin, bool start, std::string& error)','int CaptainExecuteCruise(std::uint32_t body, std::uint32_t expectedShip, std::uint32_t expectedOrigin, bool start, std::string& error, std::uint64_t expectedContext, std::uint64_t expectedSave)')
# Put the watch after existing execute/confirm functions and move status below it.
p,t=get('stats.cpp')
start=t.index('\tstd::vector<Web::Block> CaptainCruiseStatus()\n\t{')
end=t.index('\n\tstd::string CaptainCheckCruise(',start)
status=t[start:end]
assert status.count('return result;')==1
status=status.replace('\t\treturn result;','''		if (captainDirectRoute.body) {
			result.push_back(Web::Pair("Direct destination",CaptainFormName(captainDirectRoute.body)));
			result.push_back(Web::Link("Cancel direct route supervision","@cc:cruise-direct-cancel","Keep native flight control; prevent automatic recovery"));
		}
		if (!captainDirectDetail.empty()) result.push_back(Web::Paragraph(captainDirectDetail));
		return result;''')
changes[p]=t[:start]+t[end:]
replace('stats.cpp','''			return 1;
		}
		std::uint32_t current = 0;
		if (!CaptainRead(reinterpret_cast<const void*>(CaptainCourseAddress()),current))''','''			// If native Start engages synchronously, set the exact course in this
			// same game task, instead of leaving free-roam pointed at a stale target.
			if (!active()) return 1;
		}
		std::uint32_t current = 0;
		if (!CaptainRead(reinterpret_cast<const void*>(CaptainCourseAddress()),current))''')
p,t=get('stats.cpp')
start=t.index('int CaptainExecuteCruise('); end=t.index('bool CaptainCourseConfirmed(',start)
section=t[start:end]
old='return CaptainContacts::ContextCurrent(context) && !CaptainPatrolSaving() && save == CaptainPatrolSaveSerial();'
assert section.count(old)==1
section=section.replace(old,'return (!expectedContext || (context==expectedContext && save==expectedSave)) && CaptainContacts::ContextCurrent(context) && !CaptainPatrolSaving() && save == CaptainPatrolSaveSerial();')
changes[p]=t[:start]+section+t[end:]
# Existing lifecycle cancellation is called by save/load and other flight orders.
replace('stats.cpp','''	void CaptainEndContactCruiseWatch(const std::string& reason)
	{
		if (captainContactCruiseWatch.order.ship)''','''	void CaptainEndContactCruiseWatch(const std::string& reason)
	{
		CaptainCancelDirectCruise(reason);
		if (captainContactCruiseWatch.order.ship)''')
replace('stats.cpp','\tstd::vector<Web::Block> CaptainCruiseList(bool systemMap)',(HERE/'direct_cruise.inc').read_text(encoding='utf-8')+'\n'+status+'\n\tstd::vector<Web::Block> CaptainCruiseList(bool systemMap)')
replace('main.cpp','\tint g_captainCruiseTry = 0;\n\tbool g_captainCourseSent = false;','\tstd::uint64_t g_captainDirectEpoch=0,g_captainDirectSave=0;')
replace('main.cpp','\t\tg_captainCruiseTry = 0;\n\t\tg_captainCourseSent = false;','\t\tg_captainDirectEpoch=g_captainDirectSave=0;')
replace('main.cpp','\t\t\tg_captainCruiseTry=0; g_captainCourseSent=false;', '''			g_captainDirectEpoch=g_captainLoadEpoch.load(std::memory_order_acquire);
			g_captainDirectSave=Stats::CaptainPatrolSaveSerial();''')
replace('main.cpp','''		if (a_id == "@cc:cruise-status") return Stats::CaptainCruiseStatus();''','''		if (a_id == "@cc:cruise-status") return Stats::CaptainCruiseStatus();
		if (a_id == "@cc:cruise-direct-cancel") {
			if (!Ui::TakeCaptainCommand(a_id)) return {Web::Paragraph("Choose Cancel direct route again."),Web::Link("Cruise","cruise")};
			Stats::CaptainCancelDirectCruise("Direct route supervision cancelled by captain. Native Cruise control unchanged.");
			return {Web::Paragraph("Automatic recovery cancelled. Native Cruise can still be active."),Web::Link("Cruise","cruise")};
		}''')
replace('ui.cpp','to.page.rfind("@cc:cruise-go:",0)==0 ||','to.page.rfind("@cc:cruise-go:",0)==0 || to.page=="@cc:cruise-direct-cancel" ||')
p,t=get('main.cpp')
start=t.index('\t\t\t} else if (b == kStepCaptainCruise) {')
end=t.index('\n\t\t\t} else if (b == kStepPhotoMode)',start)
old=t[start:end]
if 'g_captainCruiseTry' not in old or 'CaptainCourseConfirmed' not in old: raise RuntimeError('unexpected Cruise dispatcher')
changes[p]=t[:start]+'''			} else if (b == kStepCaptainCruise) {
				const auto body=g_captainDest, ship=g_captainShip, origin=g_captainOrigin;
				g_captainDest=g_captainShip=g_captainOrigin=0;
				std::string error;
				if (!body || g_open || GameMenuOpen(true) || !CaptainOrderCurrent(g_captainDirectEpoch) ||
				    Stats::CaptainPatrolSaving() || g_captainDirectSave!=Stats::CaptainPatrolSaveSerial())
					error="Direct Cruise cancelled before activation (menu, ship or save changed).";
				else error=Stats::CaptainBeginDirectCruise(body,ship,origin);
				g_captainDirectEpoch=g_captainDirectSave=0;
				if (!error.empty()) { REX::INFO("captain direct cruise: refused: {}",error); Stats::HudNotify(error); }
'''.rstrip('\n')+t[end:]
# In the already existing game-task poll, no work when inactive except a cheap empty check.
replace('main.cpp','''			const auto observation = Stats::CaptainPollContactCruise();''','''			if (!g_open && g_steps.empty() && CaptainOrderCurrent(epoch) && !g_captainThrottleHold.Active() && !g_captainThrottleShip) {
				const auto direct=Stats::CaptainPollDirectCruise();
				if (!direct.empty()) Stats::HudNotify(direct);
			}
			const auto observation = Stats::CaptainPollContactCruise();''')
replace('main.cpp','\tStats::InstallCaptainCruiseThrottle();','\tStats::InstallCaptainCruiseThrottle();\n\tREX::INFO("captain navigation fix 0.5.28.3 ready");')
# No modifications to the logistics bridge, renderer, native shader, or other modules.
header=SRC/'captain_direct_cruise_policy.h'
if header.exists(): raise RuntimeError('Navigation overlay already present')
for p,t in changes.items(): p.write_text(t,encoding='utf-8',newline='\n')
header.write_text((HERE/header.name).read_text(encoding='utf-8'),encoding='utf-8',newline='\n')
print('Captain navigation fix 0.5.28.3: source anchors verified; logistics ABI 1.1 preserved.')
