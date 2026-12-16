#include "skeleton.h"

namespace echo {
namespace {
constexpr unsigned char data[]{
#include "echocity_raven_glb.inc"
};
}

std::span<const unsigned char> raven_glb() { return data; }

} // namespace echo
