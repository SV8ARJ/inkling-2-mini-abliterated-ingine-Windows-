#pragma once

#include "model_data.h"
#include <cuda_bf16.h>

namespace ingine::model {

void contrast_logits(float* expert, const float* amateur, cudaStream_t stream, int rows = 1);

// Project a completed early-pass residual directly through the final norm and
// vocabulary head. This logit lens approximates the omitted post-loop layers.
class LoopCD {
 public:
  explicit LoopCD(int pass) : pass_(pass), logits_(pass ? UNPADDED_VOCAB * sizeof(float) : 0) {}
  int pass() const { return pass_; }
  void apply(const Weights& weights, const float* residual, __nv_bfloat16* scratch,
             float* expert, cudaStream_t stream, const float* second = nullptr,
             const unsigned char* request_pass = nullptr);

 private:
  int pass_;
  DeviceBuffer logits_;
};

}  // namespace ingine::model
