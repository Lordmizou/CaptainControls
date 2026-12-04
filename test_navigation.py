"""Portable tests: compile the actual family helper and direct-route implementation
with a controlled native adapter. This is not a Windows/SFSE integration test.
Run after apply_navigation.py, on Linux or a machine with g++/clang++ available.
"""
from pathlib import Path
import subprocess,sys,tempfile,shutil
root=Path(sys.argv[1]).resolve(); src=root/'plugin/src'; here=Path(__file__).resolve().parent
compiler=shutil.which('g++') or shutil.which('clang++')
if not compiler: raise SystemExit('No portable C++ compiler found')
code=r'''
#include <algorithm>
#include <array>
#include <cassert>
#include <chrono>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <iostream>
#include <set>
#include <string>
#include <vector>
#include "captain_families.h"
#include "captain_direct_cruise_policy.h"
static std::chrono::steady_clock::time_point clockNow=std::chrono::steady_clock::time_point{}+std::chrono::seconds(100);
static auto FakeNow(){return clockNow;}
namespace REX { template<class... T> void INFO(T&&...){} }
struct Object { std::uint32_t id; }; Object shipObj{10}, planetObj{20};
static bool active=false, available=true, positionValid=true, saving=false, refuse=false, conflict=false, beginActive=true;
static unsigned starts=0,writes=0,contextGeneration=1;static std::uint64_t saveId=1;
static std::uint32_t course=0, observed=0;static double px=0;
static std::string gate;
static std::uintptr_t CaptainBase(){return 0x10000000;}
struct FakePosition{double xyz[4];std::uint8_t valid;std::uint8_t padding[15];};
static void* PositionBinding(void* output,void*){auto* p=static_cast<FakePosition*>(output);p->xyz[0]=px;p->xyz[1]=0;p->xyz[2]=0;p->valid=positionValid;return output;}
// Adapt the expected native-address check in the test only: the production
// function keeps its runtime offset gate. The fake invokes the same ABI layout.
static std::uintptr_t PositionAddress(){return reinterpret_cast<std::uintptr_t>(&PositionBinding);}
namespace REL {struct ID {explicit ID(int){} std::uintptr_t address()const{return PositionAddress();}};}
struct PlanetBinding {std::uintptr_t address()const{return CaptainBase()+0x2083A20;}} kGetCurrentPlanet;
static Object* PlanetOf(void*){planetObj.id=observed;return observed?&planetObj:nullptr;}
static bool CaptainReadAt(void*,int,std::uint8_t& type){type=0xBA;return true;}
static std::uint32_t FormID(void* obj){return obj?static_cast<Object*>(obj)->id:0;}
static std::uint32_t CaptainStarOf(std::uint32_t){return 1;}
static std::uint32_t CaptainStar(void*){return 1;}
static std::string CaptainFormName(std::uint32_t id){return std::to_string(id);}
static bool CaptainCruiseBindings(){return available;}
static bool CaptainPatrolSaving(){return saving;}
static std::uint64_t CaptainPatrolSaveSerial(){return saveId;}
namespace CaptainContacts {static std::uint64_t ContextVersion(){return (std::uint64_t(contextGeneration)<<32)|1;} static bool ContextCurrent(std::uint64_t x){return x==ContextVersion();}}
static void CaptainUpdateContactContext(){}
struct HomeShip {void* ref=&shipObj;};
static std::string CaptainCheckCruise(std::uint32_t,std::uint32_t& s,std::uint32_t& o){s=10;o=1;return gate;}
static std::string CaptainVesselFlightError(void*,std::uint64_t,bool,bool){return gate;}
struct CruiseState{bool available,active;std::uint32_t course;};
static CruiseState CaptainReadCruiseState(){return {available,active,course};}
static int CaptainExecuteCruise(std::uint32_t target,std::uint32_t,std::uint32_t,bool start,std::string& error,std::uint64_t c,std::uint64_t s){
 assert(CaptainContacts::ContextCurrent(c) && s==saveId && !saving);
 if(refuse){error="refused";return -1;}
 if(!active && start){++starts;active=beginActive;if(!active)return 1;}
 if(!active)return 1;
 if(course!=target){++writes;if(!conflict)course=target;}
 return 0;
}
#include "direct_test.inc"
static void tick(unsigned seconds=1){clockNow+=std::chrono::seconds(seconds);CaptainPollDirectCruise();}
static void reset(){captainDirectRoute={};captainDirectDetail.clear();active=false;available=true;positionValid=true;saving=false;refuse=false;conflict=false;beginActive=true;starts=writes=0;course=observed=0;px=0;gate.clear();}
static void begin(){assert(CaptainBeginDirectCruise(20,10,1).empty());assert(captainDirectRoute.body==20);}
int main(){
 using CaptainFamilies::Step; using CaptainDirectCruise::AfterStop; using CaptainDirectCruise::Stop;
 int checks=0;
 std::vector<std::vector<int>> groups={{0,1,2},{3},{4,5},{6},{7,8},{9}};
 int selected=0; for(int round=0;round<100;++round){std::set<int> visited;for(int i=0;i<10;++i){visited.insert(selected);selected=Step(groups,selected,1,false);}assert(visited.size()==10&&selected==0);++checks;}
 for(int round=0;round<100;++round){std::set<int> visited;for(int i=0;i<10;++i){visited.insert(selected);selected=Step(groups,selected,-1,false);}assert(visited.size()==10&&selected==0);++checks;}
 assert(Step(groups,2,1,true)==3); assert(Step(groups,3,-1,true)==0); assert(Step(groups,3,1,false)==4); assert(Step({{}, {7}, {}, {9}},7,-1,false)==9); checks+=4;
 assert(AfterStop(20,20,false,0,0)==Stop::DestinationBody);assert(AfterStop(20,21,true,1e7,0)==Stop::Retry);assert(AfterStop(20,0,true,0,0)==Stop::Retry);assert(AfterStop(20,0,true,10000,0)==Stop::Unverified);assert(AfterStop(20,0,false,0,0)==Stop::Unverified);assert(AfterStop(20,21,true,0,2)==Stop::Exhausted);checks+=6;
 // Cold start, stable lock across 3 samples, no repeated same-course writes.
 reset();begin();tick();assert(starts==1&&writes==1);tick();tick();tick();assert(captainDirectRoute.locked);for(int i=0;i<20;++i)tick();assert(starts==1&&writes==1);checks+=3;
 // No movement -> bounded retry; do not restart before cooldown expires.
 active=false;course=0;tick();assert(captainDirectRoute.retryAt!=std::chrono::steady_clock::time_point{});tick(11);assert(starts==1);tick();assert(starts==2&&captainDirectRoute.retries==1);checks+=3;
 tick();tick();tick();active=false;observed=20;tick();assert(!captainDirectRoute.body&&starts==2);++checks;
 // Stale competing route corrected once, then never fought indefinitely.
 reset();active=true;course=99;begin();tick();assert(course==20&&writes==1);course=99;tick();assert(course==20&&writes==2);course=99;tick();assert(!captainDirectRoute.body&&writes==2);checks+=3;
 // A later explicit route change is not overwritten.
 reset();active=true;course=20;begin();tick();tick();tick();assert(captainDirectRoute.locked);course=99;tick();assert(!captainDirectRoute.body&&writes==0);checks+=2;
 // Unknown body after meaningful movement -> no speculative restart.
 reset();begin();tick();tick();tick();tick();px=100000;tick();active=false;tick();assert(!captainDirectRoute.body&&starts==1);++checks;
 // Save change, manual gate and explicit cancellation each prevent further effects.
 reset();begin();++saveId;tick();assert(!captainDirectRoute.body&&!starts);++checks;
 reset();begin();gate="manual piloting";tick();assert(!captainDirectRoute.body&&!starts);++checks;
 reset();begin();CaptainCancelDirectCruise("cancelled");tick();assert(!captainDirectRoute.body&&!starts);++checks;
 reset();begin();++contextGeneration;tick();assert(!captainDirectRoute.body&&!starts);++checks;
 // Never-active mode cannot retry every sample; retry limit is two.
 reset();beginActive=false;begin();tick();for(int i=0;i<100;++i)tick();assert(starts==3&&!captainDirectRoute.body);++checks;
 std::cout<<checks<<" portable navigation assertions passed\n";
}
'''
with tempfile.TemporaryDirectory() as d:
 d=Path(d)
 # Test only the time source and the expected offset comparison against the fake native address.
 raw=(here/'direct_cruise.inc').read_text(encoding='utf-8')
 assert raw.count('std::chrono::steady_clock::now()')==2
 raw=raw.replace('std::chrono::steady_clock::now()','FakeNow()').replace('CaptainBase()+0x90E460','PositionAddress()')
 (d/'direct_test.inc').write_text(raw);(d/'test.cpp').write_text(code)
 subprocess.run([compiler,'-std=c++20','-Wall','-Wextra','-Werror','-I',str(src),str(d/'test.cpp'),'-o',str(d/'test')],check=True)
 subprocess.run([str(d/'test')],check=True)
