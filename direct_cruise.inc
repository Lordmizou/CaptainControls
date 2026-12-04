	// Direct route supervision is game-task-only, uses the original native
	// start/course calls, and never writes an encounter flag or global speed.
	struct CaptainDirectRoute {
		std::uint32_t body=0, ship=0, star=0;
		std::uint64_t context=0, save=0;
		std::chrono::steady_clock::time_point deadline{}, next{}, retryAt{};
		unsigned retries=0, writes=0, stable=0;
		bool started=false, everActive=false, locked=false, positionKnown=false;
		std::array<double,3> initial{};
		double maxDisplacement=0;
	};
	static CaptainDirectRoute captainDirectRoute;
	static std::string captainDirectDetail;
	static std::string CaptainDirectFinish(std::string detail) {
		if (captainDirectRoute.body) REX::INFO("captain direct cruise: end target={:08X} retries={} displacement_m={}: {}", captainDirectRoute.body, captainDirectRoute.retries, captainDirectRoute.positionKnown ? captainDirectRoute.maxDisplacement : -1.0, detail);
		captainDirectRoute={}; captainDirectDetail=std::move(detail); return captainDirectDetail;
	}
	void CaptainCancelDirectCruise(const std::string& reason) {
		if (captainDirectRoute.body) CaptainDirectFinish(reason);
	}
	static std::uint32_t CaptainDirectBody(void* ship) {
		if (!ship || kGetCurrentPlanet.address()!=CaptainBase()+0x2083A20) return 0;
		auto* planet=PlanetOf(ship); std::uint8_t type=0;
		if (!planet || !CaptainReadAt(planet,0x2E,type) || type!=0xBA) return 0;
		const auto id=FormID(planet);
		return CaptainStarOf(id)==captainDirectRoute.star ? id : 0;
	}
	static bool CaptainDirectPosition(void* ship,std::array<double,3>& xyz) {
		// Same verified REFR absolute-space position ABI as contact Cruise.
		struct alignas(16) Position { double xyz[4]{}; std::uint8_t valid=0; std::uint8_t padding[15]{}; } value;
		static_assert(offsetof(Position,valid)==0x20 && sizeof(Position)==0x30);
		if (!ship || REL::ID(56969).address()!=CaptainBase()+0x90E460) return false;
		reinterpret_cast<Position* (*)(Position*,void*)>(REL::ID(56969).address())(&value,ship);
		if (!value.valid || !std::isfinite(value.xyz[0]) || !std::isfinite(value.xyz[1]) || !std::isfinite(value.xyz[2])) return false;
		std::copy_n(value.xyz,3,xyz.begin()); return true;
	}
	std::string CaptainBeginDirectCruise(std::uint32_t body,std::uint32_t ship,std::uint32_t star) {
		CaptainCancelDirectCruise("Direct Cruise replaced by another order.");
		std::uint32_t actualShip=0,actualStar=0;
		const auto error=CaptainCheckCruise(body,actualShip,actualStar);
		if (!error.empty()) return error;
		if (actualShip!=ship || actualStar!=star || !CaptainCruiseBindings() || CaptainPatrolSaving()) return "Ship or save changed; Direct Cruise cancelled.";
		CaptainUpdateContactContext();
		const auto context=CaptainContacts::ContextVersion();
		HomeShip home;
		if (!home.ref || FormID(home.ref)!=ship || !CaptainContacts::ContextCurrent(context) || static_cast<std::uint32_t>(context)!=star)
			return "Direct Cruise context unavailable.";
		if (const auto gate=CaptainVesselFlightError(home.ref,context,true,false); !gate.empty()) return gate;
		const auto now=std::chrono::steady_clock::now();
		auto& route=captainDirectRoute;
		route.body=body; route.ship=ship; route.star=star; route.context=context; route.save=CaptainPatrolSaveSerial();
		route.deadline=now+std::chrono::seconds(CaptainDirectCruise::ActivationSeconds); route.next=now;
		route.positionKnown=CaptainDirectPosition(home.ref,route.initial);
		if (!CaptainContacts::ContextCurrent(context) || CaptainPatrolSaving() || route.save!=CaptainPatrolSaveSerial()) return CaptainDirectFinish("Direct Cruise cancelled after save/context change.");
		captainDirectDetail="Direct route requested: "+CaptainFormName(body)+". Waiting for native course lock.";
		REX::INFO("captain direct cruise: begin target={:08X} ship={:08X} star={:08X} position={}",body,ship,star,route.positionKnown);
		return {};
	}
	std::string CaptainPollDirectCruise() {
		using namespace CaptainDirectCruise;
		auto& r=captainDirectRoute;
		if (!r.body) return {};
		const auto now=std::chrono::steady_clock::now();
		if (now<r.next) return {};
		r.next=now+std::chrono::seconds(1);
		const auto current=[&] { return CaptainContacts::ContextCurrent(r.context) && !CaptainPatrolSaving() && r.save==CaptainPatrolSaveSerial(); };
		if (!current() || !CaptainCruiseBindings()) return CaptainDirectFinish("Direct Cruise supervision cancelled: save, system or runtime changed.");
		HomeShip home;
		if (!home.ref || FormID(home.ref)!=r.ship) return CaptainDirectFinish("Direct Cruise supervision cancelled: home ship changed.");
		if (const auto gate=CaptainVesselFlightError(home.ref,r.context,true,false); !gate.empty()) return CaptainDirectFinish("Direct Cruise supervision released: "+gate);
		if (!current() || CaptainStar(home.ref)!=r.star) return CaptainDirectFinish("Direct Cruise supervision cancelled: ship or system changed.");
		const auto state=CaptainReadCruiseState();
		if (!current()) return CaptainDirectFinish("Direct Cruise supervision cancelled after save/context change.");
		if (!state.available) return {}; // temporary native observation gap; never write blind
		std::array<double,3> xyz{};
		const bool positionNow=CaptainDirectPosition(home.ref,xyz);
		if (!current()) return CaptainDirectFinish("Direct Cruise supervision cancelled after position sample.");
		if (r.positionKnown && positionNow) r.maxDisplacement=std::max(r.maxDisplacement,std::hypot(xyz[0]-r.initial[0],xyz[1]-r.initial[1],xyz[2]-r.initial[2]));
		if (state.active) {
			r.started=true; r.everActive=true;
			if (r.retryAt!=std::chrono::steady_clock::time_point{} && state.course!=r.body)
				return CaptainDirectFinish("Another controller started Cruise during recovery. Direct route released.");
			r.retryAt={};
			if (state.course==r.body) {
				if (r.stable<StableSamples) ++r.stable;
				if (!r.locked && r.stable>=StableSamples) {
					r.locked=true; captainDirectDetail="Direct route locked: "+CaptainFormName(r.body)+". Arrival not yet verified.";
					REX::INFO("captain direct cruise: stable lock {:08X}; retries={}",r.body,r.retries);
					return captainDirectDetail;
				}
				return {};
			}
			r.stable=0;
			if (r.locked) return CaptainDirectFinish("Native Cruise course changed after lock. Another controller or manual command has priority; select the destination again.");
			if (r.writes>=MaxCourseWrites || now>=r.deadline) return CaptainDirectFinish("Direct Cruise could not hold the selected course. Check Starmap Cruise for a conflicting route.");
			++r.writes;
			std::string error;
			const int result=CaptainExecuteCruise(r.body,r.ship,r.star,false,error,r.context,r.save);
			REX::INFO("captain direct cruise: course request target={:08X} old={:08X} write={} result={}",r.body,state.course,r.writes,result);
			if (result<0) return CaptainDirectFinish(error);
			return {};
		}
		// Native Cruise is off. Only a current-body match is an observed arrival
		// identity; it is not an exact range measurement. Unknown + real movement
		// is ambiguous, so never force a new Cruise start in that case.
		if (r.retryAt!=std::chrono::steady_clock::time_point{}) {
			if (now<r.retryAt) return {};
			const auto observed=CaptainDirectBody(home.ref);
			if (!current()) return CaptainDirectFinish("Direct Cruise recovery cancelled after context change.");
			if (observed==r.body) return CaptainDirectFinish("Destination body observed after Cruise disengaged: "+CaptainFormName(r.body)+".");
			if (AfterStop(r.body,observed,r.positionKnown && positionNow,r.maxDisplacement,r.retries)!=Stop::Retry)
				return CaptainDirectFinish("Direct Cruise recovery stopped: destination or movement could not be safely verified.");
			++r.retries; r.retryAt={}; r.started=false; r.everActive=false; r.locked=false; r.stable=0; r.writes=0;
			r.deadline=now+std::chrono::seconds(ActivationSeconds);
			// Measure displacement anew for each bounded attempt.
			r.positionKnown=positionNow; r.initial=xyz; r.maxDisplacement=0;
		}
		if (r.everActive || (r.started && now>=r.deadline)) {
			const auto observed=CaptainDirectBody(home.ref);
			if (!current()) return CaptainDirectFinish("Direct Cruise supervision cancelled after context change.");
			REX::INFO("captain direct cruise: stopped target={:08X} observed={:08X} movement_m={} retries={}",r.body,observed,r.positionKnown && positionNow ? r.maxDisplacement : -1.0,r.retries);
			switch (AfterStop(r.body,observed,r.positionKnown && positionNow,r.maxDisplacement,r.retries)) {
			case Stop::DestinationBody: return CaptainDirectFinish("Destination body observed after Cruise disengaged: "+CaptainFormName(r.body)+".");
			case Stop::Retry:
				r.retryAt=now+std::chrono::seconds(RetrySeconds);
				captainDirectDetail="Cruise stopped before destination was confirmed. Retrying the same route after cooldown.";
				return captainDirectDetail;
			case Stop::Exhausted: return CaptainDirectFinish("Cruise stopped before destination; recovery limit reached. Select the destination again.");
			case Stop::Unverified: return CaptainDirectFinish("Cruise ended; destination could not be verified. No automatic restart.");
			}
		}
		if (!r.started) {
			r.started=true; r.stable=0; r.deadline=now+std::chrono::seconds(ActivationSeconds);
			std::string error;
			const int result=CaptainExecuteCruise(r.body,r.ship,r.star,true,error,r.context,r.save);
			REX::INFO("captain direct cruise: native start target={:08X} retry={} result={}",r.body,r.retries,result);
			if (result<0) return CaptainDirectFinish(error);
			if (result==0) ++r.writes;
		}
		return {};
	}
