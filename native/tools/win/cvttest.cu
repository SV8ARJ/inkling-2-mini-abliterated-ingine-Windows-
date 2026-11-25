#include <cstdint>
__global__ void k(const unsigned short* in, unsigned* out) {
  unsigned r;
  unsigned short u = in[threadIdx.x];
  asm("cvt.rn.bf16x2.e4m3x2 %0, %1;" : "=r"(r) : "h"(u));
  out[threadIdx.x] = r;
}
