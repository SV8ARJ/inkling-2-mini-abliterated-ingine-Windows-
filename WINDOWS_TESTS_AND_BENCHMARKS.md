# Windows CUDA: tests and benchmarks

Results recorded November 28, 2026. This is a local Windows port of
[ingine](https://github.com/satellitedown/inkling-2-mini-abliterated-ingine),
not an official upstream benchmark.

## Configuration

- GPU: NVIDIA GeForce RTX 5090, 32,607 MiB reported; driver 621.40.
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
