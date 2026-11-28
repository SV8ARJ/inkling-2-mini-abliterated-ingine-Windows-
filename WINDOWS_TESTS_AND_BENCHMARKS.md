# Windows CUDA: tests and benchmarks

**GPU power limit: 400 W, capped using MSI Afterburner.**

Results recorded November 28, 2026. This is a local Windows port of
[ingine](https://github.com/satellitedown/inkling-2-mini-abliterated-ingine),
not an official upstream benchmark.

## Log summary at a glance

`ARJ-001`, November 27–28, approximately 24 hours 45 minutes; mixed agent
activity and synthetic tests. Medians and p90s are per request unless noted.

| Metric | Result |
|---|---:|
| Accepted / completed requests | 3,050 / 3,045 |
| Completions ending in tool calls | 2,776 |
| Prompt size, median / p90 | 109,132 / 207,077 tokens |
| Token-weighted prompt reuse | 97.3% |
| Time to first token, median / p90 | 0.143 / 1.167 s |
| Decode rate, median for completions ≥100 tokens | 452.4 tok/s |
| RAM restores; median / p90 restore time | 367; 0.219 / 0.365 s |
| Timestamped errors or warnings | 0 detected |

Five accepted requests lack completion summaries; absence of logged errors
does not establish that every request succeeded. See the log section below
for definitions and limitations.

## Configuration

- GPU: NVIDIA GeForce RTX 5090, 32,607 MiB reported; driver 621.40. Power capped at 400 W using MSI Afterburner.
- CPU: Intel Core i7-11700K; system RAM: approximately 80 GiB.
- OS: Windows 10 Pro 22H2 (build 19045); CUDA toolkit 13.4.92; MSVC 19.44.
- Model: Inkling-2-Mini, pinned revision `cea73d67cd0e424c14c8b5cd276a9a2c2a5d7cbd`, with the project's ablation file.
- Flags: `--dense-fp8 --kv-fp8 --spec --max-ctx 327680`.
- `ARJ-001`: Windows branch before upstream `226aa2e`. `ARJ-002`: merge commit `46af11d`, including that upstream optimization commit.

## Decode and prefill

The supplied `ingine-bench` was run sequentially, first the `ARJ-001` backup
and then `ARJ-002`, with the same model and flags above, `--tokens 1024
--runs 6 --long-prompt 20000`. The benchmark uses its built-in chat and code
prompts and greedy decoding. Values are its reported mean decode rates; prefill
is a single synthetic 20,000-token measurement per version.

| Measurement | ARJ-001 | ARJ-002 | Change |
|---|---:|---:|---:|
| Chat decode | 524.6 tok/s | 535.1 tok/s | +2.0% |
| Code decode | 587.3 tok/s | 607.0 tok/s | +3.4% |
| 20K prefill | 10,588 tok/s | 10,587 tok/s | effectively unchanged |
| Reported GPU allocation at load | 26.37 GB | 26.42 GB | +0.05 GB |

These are single sequential benchmark sessions, not interleaved trials;
background load and generated token sequences can affect comparisons. They
do not establish performance at other context lengths or sampling settings.

## ARJ-002 server regression

The server used the same model flags, plus `--park-ram-mb 20480`. Tests used
the OpenAI-compatible `/v1/chat/completions` endpoint.

- **Long-context retrieval and reuse:** two distinct 294,460-token prompts
  with needles around 90% depth returned the expected codes. Alternating
  follow-ups restored 294,460 tokens from RAM and prefilled 29 each.
  Initial requests took 50.0 and 50.7 seconds; follow-ups took 1.48 seconds
  each. The follow-ups included prior assistant answers, so the initial
  requests test retrieval; server logs establish reuse.
- **Retrieval with distractors:** 3/3 expected codes found in a varied
  approximately 98K-token synthetic archive.
- **RAM pressure:** six distinct 270,047-token prompts and a revisit returned
  the expected markers. The oldest revisit showed `reuse=none` and a full
  prefill, consistent with eviction under the 20 GiB RAM budget. Eviction
  itself was not explicitly logged.
- **Image and tools:** an image was described correctly; after switching
  conversations, the image prefix was restored (`reused=487`, `prefilled=31`,
  `encoded=0`). The previous assistant description was in the follow-up.
  A separate structured tool-call request returned the expected function and
  argument.
- **Short soak:** 30/30 small requests returned expected answers. This is not
  an all-day stability or memory-growth test.

## Automated tests on Windows

Built from the merged source with tests enabled. Of the GPU-labelled tests,
**21 passed and 4 benchmark/profile tests skipped**; none failed. Coverage
included kernel bitlock, model reuse, vision, prefill, speculative decoding
and sampling fidelity.

The available CPU subset had **7 passes, 1 skip and 1 failure**. The
`serve_scheduler` assertion expected a GCC-style exception type string, while
MSVC included `class` in the reported string. Four targets could not be built:
three use the POSIX-only `mkdtemp`, and one uses `arpa/inet.h`. MSVC also
ignored GCC-specific floating-point oracle flags, so oracle tests are not
equivalent to an upstream Linux run. The full upstream suite was not validated
on Windows.

## ARJ-001: approximately one day of server logs

The deployment log covers November 27, 11:18 through November 28, 12:04,
approximately **24 hours 45 minutes**. It combines ordinary agent use with
our synthetic long-context, image, parking-pressure and soak tests; it is
not a controlled benchmark or a pure production workload. Statistics are
from logged request IDs, with percentiles calculated per request.

- **Requests and operations:** 3,050 accepted requests; 3,045 have a
  completion summary and all 3,050 have a reuse summary. Of the completed
  requests, 2,776 ended in tool calls, 268 stopped normally and one reached
  its length limit. Five accepted requests have no completion summary in this
  log; their outcome cannot be determined from these summaries alone.
- **Context and output:** median completed prompt was 109,132 tokens; p90
  was 207,077 and maximum was 294,489. Median completion was 230 tokens;
  p90 was 1,344. Prompt totals count repeated conversation history on each
  request, not unique text.
- **Reuse:** of 3,050 reuse summaries, 2,409 were `extend`, 368 `parked`,
  67 `checkpoint` and 206 `none`. Across those summaries, 332.56 million
  prompt tokens were reused and 9.36 million were newly prefilled: **97.3%
  token-weighted reuse**. This is not the same as a request hit rate and is
  influenced by repeated large contexts and synthetic tests.
- **Prefill:** median newly prefilled tokens per request were 372 (p90
  2,554). Median reported prefill time was 0.143 s (p90 0.786 s). For
  `extend` requests the median was 0.121 s; for `parked` requests it was
  0.739 s, including context-switching work.
- **RAM parking:** 532 RAM park events and 367 RAM restore events were
  logged. The median restored checkpoint was 2,318 MiB and 129,105 tokens;
  median restore time was 0.219 s (p90 0.365 s). These are event statistics,
  not a measurement of total or peak RAM consumption.
- **Latency:** median time to first token was 0.143 s (p90 1.167 s);
  median acceptance-to-completion interval was 0.887 s (p90 4.537 s).
  These cover mixed prompt and output sizes. Queued time rounded above zero
  for 245 of 3,045 completed requests; p95 was 0.975 s and the maximum was
  110.901 s.
- **Decode:** median reported decode rate was 473.4 tok/s across completed
  requests; for the 2,354 completions of at least 100 tokens, the median was
  452.4 tok/s (p90 619.0). These are per-request medians, not aggregate
  throughput, and differ from the controlled benchmark above.
- **Images:** 168 request summaries reported images; 69 reported `encoded=1`
  and 99 `encoded=0`. These describe image processing, not independent
  correctness checks.

No `ERROR`, `WARN` or `WARNING` entries were detected in the timestamped
log lines. That does not prove every request succeeded or rule out unlogged
problems; the log does not contain continuous RAM/VRAM measurements and
cannot establish absence of memory growth.
