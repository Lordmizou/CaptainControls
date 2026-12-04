#pragma once
#include <cstdint>
namespace CaptainDirectCruise {
inline constexpr unsigned MaxRetries=2, MaxCourseWrites=2, StableSamples=3;
inline constexpr int ActivationSeconds=8, RetrySeconds=12;
inline constexpr double StationaryMetres=1000.0;
enum class Stop { DestinationBody, Retry, Unverified, Exhausted };
// A native Cruise-off event by itself is not arrival. An exact native current
// body is useful, but is orbit identity, not a measured planet range.
inline constexpr Stop AfterStop(std::uint32_t target, std::uint32_t observed,
                               bool displacementKnown, double maxDisplacement, unsigned retries) {
    if (target && observed==target) return Stop::DestinationBody;
    if ((observed && observed!=target) || (displacementKnown && maxDisplacement>=0 && maxDisplacement<StationaryMetres))
        return retries<MaxRetries ? Stop::Retry : Stop::Exhausted;
    return Stop::Unverified;
}
}
