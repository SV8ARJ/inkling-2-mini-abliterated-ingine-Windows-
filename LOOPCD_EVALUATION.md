# LoopCD evaluation — Inkling-2-Mini on Windows

## Deployment decision

Keep DSpark alone as the default. It solved all 24 HumanEval+ tasks at medium reasoning effort and had the shortest median response time. On a harder six-task LiveCodeBench sample, each replay variant solved one additional problem, but they solved different problems and both took longer. The installed `ARJ-023` binary supports request lens selection, with LoopCD and request selection off in both existing launch profiles.

## Configurations

`--loop-cd` enables the logit lens; `--loop-cd-replay` switches to a separate reduced-pass forward path through the post-loop layers. `--loop-cd-pass 1` is the default, with `2` also supported. The expert always uses all three passes. Both methods support `--spec` (DSpark); the comparisons below used its default threshold of `0.8` unless noted. [`testServer.cmd`](testServer.cmd) lists the ten configurations, including the two baselines.

## Coding: six-task LiveCodeBench pre-evaluation (`ARJ-022`)

Pinned [code_generation_lite `test6.jsonl` at `0fe84c3`](https://huggingface.co/datasets/livecodebench/code_generation_lite/blob/0fe84c3912ea0c4d4a78037083943e8f0c4dd505/test6.jsonl): medium tasks `abc387_c`, `abc388_c`, `abc389_d`; hard tasks `abc387_f`, `abc388_f`, `abc388_e`. One greedy Python 3 stdin/stdout generation per task and mode, with thinking enabled, `reasoning_effort: medium`, DSpark threshold `0.8`, and an 8,192-token completion cap. A pass required all public cases and up to 16 sampled hidden cases (seed `58221`, including the largest eligible input; input and output each limited to 262,144 characters). This is a fixed-budget subset check, not an official LiveCodeBench score.

| Mode | Medium | Hard | Total | Paired wins / losses vs. DSpark | Unfinished | Median response |
|---|---:|---:|---:|---:|---:|---:|
| DSpark | 3/3 | 0/3 | 3/6 | — | 2 | 11.55 s |
| Lens 1 + DSpark | 3/3 | 0/3 | 3/6 | 0 / 0 | 3 | 14.09 s |
| Lens 2 + DSpark | 2/3 | 0/3 | 2/6 | 0 / 1 | 4 | 19.20 s |
| Replay 1 + DSpark | 3/3 | 1/3 | 4/6 | 1 / 0 | 2 | 18.01 s |
| Replay 2 + DSpark | 3/3 | 1/3 | 4/6 | 1 / 0 | 2 | 25.46 s |

Replay 1 solved `abc388_e` (8,014 tokens); replay 2 solved `abc387_f` (8,091 tokens). No mode solved `abc388_f` within budget. DSpark's completed solution to `abc387_f` failed a public case; its other two hard responses reached the cap. Overall, 13 of 30 responses were unfinished. The run distinguishes what passed within the fixed budget; it does not establish accuracy on responses that reached the cap.

### Targeted 20,000-token retry

Only the 13 unfinished runs were repeated, with the same prompts, medium effort, greedy decoding, and hidden tests. **11 still hit the cap, two finished with wrong answers, and no score improved.** Replay 1's `abc387_f` failed a public test after 11,235 tokens (40.0 s); replay 2's `abc388_e` failed a hidden test after 14,355 tokens (61.2 s). The longest retry took 84.8 s.

| Mode | Retried | Still unfinished | Correct after merging retries |
|---|---:|---:|---:|
| DSpark | 2 | 2 | 3/6 |
| Lens 1 + DSpark | 3 | 3 | 3/6 |
| Lens 2 + DSpark | 4 | 4 | 2/6 |
| Replay 1 + DSpark | 2 | 1 | 4/6 |
| Replay 2 + DSpark | 2 | 1 | 4/6 |

## Coding: paired 24-task HumanEval+ comparison (`ARJ-022`)

HumanEval+ v0.1.10, base and extended inputs, one greedy generation per task. All modes used DSpark and the same prompts. The fixed task IDs were `17, 19, 29, 3, 36, 21, 74, 54, 63, 76, 64, 79, 96, 108, 113, 107, 90, 100, 150, 157, 131, 149, 135, 128`. Restricted-runner blocks on reviewed standard-library or builtin usage were rechecked without changing the generated solutions.

| Mode | Thinking off | Wins / losses vs. DSpark, off | Median response, off | Medium | Unfinished, medium | Median response, medium |
|---|---:|---:|---:|---:|---:|---:|
| DSpark | 22/24 | — | 0.193 s | 24/24 | 0 | 1.015 s |
| Lens 1 + DSpark | 21/24 | 0 / 1 | 0.239 s | 24/24 | 0 | 1.535 s |
| Lens 2 + DSpark | 22/24 | 1 / 1 | 0.257 s | 23/24 | 1 | 1.416 s |
| Replay 1 + DSpark | 20/24 | 0 / 2 | 0.275 s | 24/24 | 0 | 1.450 s |
| Replay 2 + DSpark | 21/24 | 0 / 1 | 0.348 s | 23/24 | 1 | 1.551 s |

Thinking-off requests used `enable_thinking: false`; none hit the 4,096-token cap. The medium run used `enable_thinking: true` and `reasoning_effort: medium`. Four responses hit the initial 4,096-token cap and were retried at 16,384. DSpark recovered task 76, and replay 2 recovered task 76; lens 2 task 76 and replay 2 task 36 remained unfinished. Medium scores and timings incorporate those retries. Lens 2's thinking-off win was `odd_count`; its loss was `is_simple_power`.

## Earlier coding checks

| Build and sample | Mode | Passed | Median response | Median decode |
|---|---|---:|---:|---:|
| `ARJ-019`, 16 HumanEval+ tasks | DSpark | 14/16 | 0.233 s | 680 tok/s |
| `ARJ-019`, same tasks | Lens 2 + DSpark | 14/16 | 0.264 s | 518 tok/s |
| `ARJ-020`, same tasks, no DSpark | Plain | 14/16 | 0.418 s | 301 tok/s |
| `ARJ-020`, no DSpark | Lens 2 | 14/16 | 0.430 s | 272 tok/s |
| `ARJ-020`, no DSpark | Replay 1 | 13/16 | 0.711 s | 162 tok/s |
| `ARJ-020`, no DSpark | Replay 2 | 13/16 | 0.903 s | 131 tok/s |

All six rows used thinking off. The first pair traded `minPath` and `tri` and both missed `is_nested`. No coding response hit the cap.

## Other checks and preliminary benchmarks

- **GSM8K, 64 held-out problems (`ARJ-018`, thinking off):** plain 61/64 at 302 tok/s; lens 1 63/64 at 271 tok/s; lens 2 61/64 at 268 tok/s; DSpark 61/64 at 535 tok/s. All returned a final answer. The same required weather-tool call succeeded across all four modes with thinking enabled and was absent across all four with thinking disabled.
- **AIME 2024, eight problems (`ARJ-019`, high effort):** 43/48 responses hit the initial 2,048-token cap. The 100,000-token rerun was canceled after individual responses ran for several minutes. At 16,384, completed mode totals were plain 8/8, DSpark 7/8, and lens 1 without DSpark 5/8; the remaining sweep was stopped.
- **MATH-500, 16 numeric problems (`ARJ-019`, thinking off):** initial 1,024-token scores, in order plain / DSpark / lens 1 / lens 1 + DSpark / lens 2 / lens 2 + DSpark: 13 / 12 / 13 / 12 / 14 / 13. After retrying the capped cases at 16,384: 14 / 14 / 15 / 14 / 14 / 14. Four responses still hit the cap. A separate fresh 12-task level-5 sample hit the DSpark baseline ceiling (12/12 versus lens 2 + DSpark 11/12).
- **MMLU-Pro, 40 paired multiple-choice questions (`ARJ-019`):** DSpark 23/40, lens 2 + DSpark 20/40 (0 wins, 3 losses). No cutoffs. Accepting a repeated answer letter adds one correct response to each and leaves the gap unchanged.
- **DSpark replay compatibility (`ARJ-021`):** greedy and sampled smoke requests completed with both replay passes. Some greedy strings differed with speculation enabled. One longer response showed that narrow verification could be faster than replay alone while always verifying all seven drafts could be slower.
- **Vision (`ARJ-022`):** all ten configurations passed red/blue identification, a repeated image prompt, and a follow-up about the original image. Replay shares the expert's image embeddings within a request, but re-encodes images when rebuilding its prompt state in later requests.

## Deployment regression: shared prefill and RAM parking

Isolated HTTP tests on the RTX 5090 used dense FP8, FP8 KV, DSpark, vision, streaming usage, `--park-mb 0`, and `--park-ram-mb 20480`. `ARJ-014` and `ARJ-022` with LoopCD off used a 327,680-token context; `ARJ-022` replay pass 1 used a 245,760-token context and included an image in each long conversation.

| Build and mode | Cold prefill HTTP time (two prompts) | Exact RAM restore HTTP time | RAM-restored follow-up HTTP time (two prompts) |
|---|---:|---:|---:|
| `ARJ-014`, deployed baseline | 33.12–34.28 s | 1.02 s | 0.55–1.37 s |
| `ARJ-022`, LoopCD off | 32.24–32.78 s | 0.90 s | 0.47–1.22 s |
| `ARJ-022`, replay 1 + DSpark | 47.60–48.23 s | 16.25 s | 15.89–16.63 s |

All three modes retrieved the expected tickets in five requests per mode. Logs verified **3,814 MiB RAM checkpoints** with 224,867–224,873 reused tokens: the exact restore prefilled zero expert tokens; each restored follow-up prefilled 23. Replay still rebuilds its reduced-pass context from scratch, which explains the long HTTP times despite expert reuse. These timings are one regression run, not a throughput benchmark.

All modes passed four streaming-usage cases (omitted options, empty options, explicit opt-out and opt-in), two image color checks and a required tool call. The two short greedy text outputs matched between `ARJ-014` and `ARJ-022` with LoopCD off. `text_stream` passed; `serve_scheduler` failed on an unchanged Windows assertion expecting an exception type string without the MSVC `class` prefix.

The rebuilt Windows CUDA regression set passed all six tests: `model_reuse`,
`prefill_rows`, `prefill_model_kvfp8`, `spec_accept`, `spec_sampling_fidelity`,
and `spec_forced`.

The installed `ARJ-022` binary passed an additional loopback smoke test on port
11435 with LoopCD off and the live 327,680-token profile: streaming usage,
images, tool calls, and text generation. The verified rollback executable is
`L:\bin\ingine\ingine-serve-ARJ-014-before-LoopCD.exe`.

## Per-request lens selection (`ARJ-023`)

With DSpark enabled, alternating `low`, `lowl1`, and `lowl2` on one server
matched the corresponding static server outputs on a greedy smoke prompt.
The server rejected a lens suffix when started without `--allow-request-loop-cd`.
Six retrieval requests switched between plain decoding and lens passes 1 and 2
across two 224,867–224,869-token conversations, with thinking disabled to
score the visible answer. All six returned the expected ticket. Both forced
RAM restores logged zero prefilled tokens after switching modes.

After deployment, the installed executable passed the live-profile loopback
smoke test with the feature off and accepted both lens suffixes when started
with `--allow-request-loop-cd`. The verified rollback executable is
`L:\bin\ingine\ingine-serve-ARJ-022-before-request-LoopCD.exe`.

## llama-swap Activity and request-mode smoke test (`ARJ-024`)

`ARJ-024` is installed at `L:\bin\ingine\ingine-serve.exe`. It reports
llama.cpp-compatible response timings for cached tokens, prefill and decode
rates, and verified/accepted DSpark drafts. An exact cache hit has no prefill
rate. In a smoke test through llama-swap v275, the cold request recorded 119
accepted out of 195 verified drafts and about 378 decode tok/s; the repeat
reported all 30 prompt tokens cached. The rollback executable is
`L:\bin\ingine\ingine-serve-ARJ-023-before-activity-metrics.exe`.

The running llama-swap profile on `127.0.0.1:11435` was verified with model
`G-INKLING-FREE-INGINE`, `--spec`, and `--allow-request-loop-cd`, with no
startup lens. All nine combinations of `low`, `medium`, and `high` with no
suffix, `l1`, or `l2` returned HTTP 200 and the expected answer.
