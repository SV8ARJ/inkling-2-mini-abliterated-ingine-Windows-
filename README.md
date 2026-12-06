# Windows CUDA fork
Made with love and Terra6.1
  
This fork extends [satellitedown's ingine](https://github.com/satellitedown/inkling-2-mini-abliterated-ingine)
with a Windows build and deployment for an RTX 5090. The original project's README follows below; its Linux installer,
commands and performance figures describe upstream and should not be assumed to apply to Windows.

**Our tests used an RTX 5090 capped at 400 W with MSI Afterburner.**

### What this fork adds

- A Windows/MSVC build using a private CUDA 13.4 toolkit, plus Windows launcher scripts and a portable model-download lock.
- Optional RAM-backed conversation parking (`--park-ram-mb`) alongside VRAM parking, with prefix-based restore and
  least-recently-used eviction. Requests still run one at a time.
- Server build identification (`ARJ-001`, `ARJ-002`, ...), request IP and prompt-token logging, and a launcher that
  keeps console output while saving a per-run log.
- A tested configuration with **327,680 tokens of context**, FP8 dense and KV, DSpark speculative decoding, image
  input, and OpenAI-compatible **Chat Completions** (`/v1/chat/completions`), including tool calls. The separate
  `/v1/responses` endpoint is not implemented.
- Experimental [LoopCD](#opt-in-loopcd), including per-request lens selection with DSpark and image input.

The Windows scripts reflect the author's local setup and may need path and toolchain adjustments; the upstream
one-line Linux installer below is not a Windows installer. The tested server has no authentication; protect it from
untrusted networks, especially when binding to `0.0.0.0`.

### Windows server example with 20Gb RAM for parked conversations.

From a deployment directory containing the executable, CUDA DLLs and model files:

```bat
ingine-serve.exe --model-dir models\Inkling-2-Mini --engine ^
  --model-id INKLING-2-MINI ^
  --ablation models\Inkling-2-Mini\inkling-2-mini-abliterated.safetensors ^
  --dense-fp8 --kv-fp8 --spec --max-ctx 327680 ^
  --park-ram-mb 20480 --host 127.0.0.1 --port 11435
```

This advertises the model as `INKLING-2-MINI`. The example binds to localhost; use `--host 0.0.0.0` only on a
trusted network. The ablation and model paths are relative to the current directory.

| Option or feature             | Purpose                                                                               |
| ----------------------------- | ------------------------------------------------------------------------------------- |
| `--model-id INKLING-2-MINI`   | Name advertised to API clients.                                                       |
| `--max-ctx 327680`            | Set the maximum context to 327,680 tokens.                                            |
| `--dense-fp8 --kv-fp8 --spec` | Enable FP8 dense and KV paths and speculative decoding.                               |
| `--park-ram-mb 20480`         | Allow up to 20 GiB for RAM-backed parked conversations; `0` disables RAM parking.     |
| `--park-mb`                   | Set the VRAM parking budget; when omitted, the server chooses a budget automatically. |
| `--host` / `--port`           | Set the listening address and port; the server has no authentication.                 |
| `--version`                   | Print the numbered Windows server build, for example `ARJ-002`.                       |
| `--default-stream-usage` | Include usage in streaming responses by default; clients can explicitly disable it with `stream_options.include_usage: false`. |
| `--loop-cd` | Experimental [LoopCD](https://arxiv.org/abs/2609.24196) logit lens. Off by default; supports images and may be combined with `--spec`. |
| `--loop-cd-pass 1\|2` | Select the early pass to contrast against the full three-pass output. Default: 1. |
| `--loop-cd-replay` | Use a separate reduced-pass forward path through the post-loop layers for the contrast logits. Requires `--loop-cd`; may be combined with `--spec`. |
| `--allow-request-loop-cd` | Accept `reasoning_effort` lens suffixes, e.g. `lowl1`, `lowl2` or `mediuml2`. Off by default; works with `--spec`, and cannot be combined with replay. |

Starting with `ARJ-024`, Chat Completions also reports llama.cpp-compatible
`timings` for llama-swap's Activity page: cached prompt tokens, prefill and
decode rates, and verified/accepted drafts when DSpark runs. An exact cache
hit has no prefill rate because no new prompt tokens were processed.

### Opt-in LoopCD

LoopCD keeps the expert's three trained passes. The logit lens scores one early
pass with the final norm and vocabulary head, then contrasts those scores with
the expert's prediction. Post-loop replay instead scores the early prediction
after running it through the post-loop layers with separate inference state.
Both methods support DSpark and image prompts. Replay uses extra memory and
rebuilds its reduced-pass prompt context, even when the expert restores from RAM.

**Select the lens per request (`ARJ-023` or later).** Add
`--allow-request-loop-cd` to the server command above, or to the model's `cmd`
in llama-swap. No `--loop-cd` or `--loop-cd-pass` flag is needed for per-request
selection. Send this JSON body to
`POST /v1/chat/completions`:

```json
{
  "model": "INKLING-2-MINI",
  "messages": [
    { "role": "user", "content": "Write a Python function that validates balanced parentheses." }
  ],
  "reasoning_effort": "lowl2"
}
```

`lowl1` and `lowl2` both use `low` thinking, with lens pass 1 and 2 respectively.
The same suffixes work with other effort levels, such as `mediuml2`. An
unsuffixed effort uses the startup decoding mode. Per-request selection does
not support replay; to test replay, start the server with
`--loop-cd --loop-cd-replay --loop-cd-pass 1` (or `2`).

On request-selectable servers, checkpoints retain the plain and both lens
first-token scores so mode switches work across prefix reuse and RAM restores.
These servers reserve lens scratch and run the extra projection even on plain
requests. Leave the startup flag off to avoid that cost.

See [LoopCD evaluation and regression results](LOOPCD_EVALUATION.md) for the
coding comparisons and 225K-token RAM-restore checks. DSpark alone remains the
recommended default for coding; the tests did not establish a repeatable LoopCD gain.

Request logs include the connecting IP, prompt-token count, timing and reuse information. The optional
`start-serve-logged.cmd` launcher runs a deployment's `start-serve.cmd`, retaining console output and saving a
per-run log; it is not a server command-line parameter. Behind a proxy, the logged IP may be the proxy's address.

### Windows results at a glance

On Windows 10 Pro with an RTX 5090 at 400 W, CUDA 13.4.92 and the pinned model:

| `ingine-bench` measurement      | ARJ-001      | ARJ-002          | Change    |
| ------------------------------- | ------------:| ----------------:| ---------:|
| Chat decode                     | 524.6 tok/s  | **535.1 tok/s**  | +2.0%     |
| Code decode                     | 587.3 tok/s  | **607.0 tok/s**  | +3.4%     |
| Synthetic 20K-token prefill     | 10,588 tok/s | **10,587 tok/s** | unchanged |
| Reported GPU allocation at load | 26.37 GB     | 26.42 GB         | +0.05 GB  |

Decode figures are means of six runs; prefill was measured once per version. These were sequential,
non-interleaved sessions, and results are workload-specific rather than guaranteed speeds.

Two distinct 294,460-token needle tests returned the correct answers; alternating follow-ups restored their
294,460-token prefixes from RAM and prefilled 29 tokens each. Further checks covered 98K-token retrieval with
distractors, image reuse, tool calls, parking under RAM pressure and a 30-request soak. Of the available Windows
GPU-labelled automated tests, **21 passed and four benchmark/profile tests skipped**. The CPU subset had seven
passes, one skip and one failure attributable to an MSVC exception-string expectation; four other targets did not
build due to POSIX-only test code. Long-term memory growth remains unverified.

An approximately 25-hour `ARJ-001` log contained both agent use and synthetic tests (pi, hermes, opencode from 4 different clients, random RL use):

| Log metric                              | Result                   |
| --------------------------------------- | ------------------------:|
| Accepted / completed requests           | 3,050 / 3,045            |
| Completions ending in tool calls        | 2,776                    |
| Prompt size, median / p90               | 109,132 / 207,077 tokens |
| Token-weighted prompt reuse             | 97.3%                    |
| Time to first token, median / p90       | 0.143 / 1.167 s          |
| Median decode, completions ≥100 tokens  | 452.4 tok/s              |
| RAM restores; median / p90 restore time | 367; 0.219 / 0.365 s     |

Five requests lacked completion summaries; the log does not establish all-day memory stability. See
**[Windows tests, benchmarks and log analysis](WINDOWS_TESTS_AND_BENCHMARKS.md)** for methods, results and
limitations.

---

# Original upstream README

# Inkling-2-Mini abliterated: ingine

An abliterated [thinkingmachines/Inkling-2-Mini](https://huggingface.co/thinkingmachines/Inkling-2-Mini) served
by **ingine**, a custom CUDA inference engine for one RTX 5090. It answers harmful test prompts instead of refusing
them, directly and after reasoning (refusal phrases in 1 of 104 and 3 of 48 answers, the 3 followed by the requested
text), and stays close to the original elsewhere (KL divergence 0.014 on harmless answers). ingine
generates 490-560 tokens/s, reads prompts at 6,200-10,900 tokens/s, takes images as well as text and serves
262,144 tokens of context through an OpenAI-compatible API.

The installer sets everything up and downloads the ready-to-run model from Hugging Face,
[satellitedown/Inkling-2-Mini-abliterated-ingine](https://huggingface.co/satellitedown/Inkling-2-Mini-abliterated-ingine)
(20.2 GB, pinned to one revision and checked file by file).

## Run

You need **Linux x86_64, an NVIDIA GPU with compute capability 12.0 and at least 32 GB of memory (RTX 5090), an
NVIDIA driver for CUDA 13 (580 or newer), a C++20 compiler (GCC 12 to 16; the menu offers to install one), and
about 24 GB of free disk** (20.2 GB of model files; the private CUDA toolkit, the build tools and the build take
about 1.2 GB, uv's download cache about 1 GB more). The RTX PRO 6000, 5000 and 4500 Blackwell cards are also
compute capability 12.0 but untested. Other GPUs are not supported: the kernels are built for `sm_120a` and decode
the routed experts with Blackwell's FP4 conversion instructions. The installer does not install or change GPU
drivers. The server is a C++/CUDA program: it needs no Python or PyTorch to run.

Install with one command. It clones this repository to `~/inkling-2-mini-abliterated-ingine` and opens its menu:

```bash
curl -fsSL https://raw.githubusercontent.com/satellitedown/inkling-2-mini-abliterated-ingine/main/get.sh | bash
```

Choose **1** to install (build tools, CUDA toolkit, build of the C++ engine and model download), then **5** to add
the `ingine` command and `ingine start` to run the server. Run the same command again any time to get back to the
menu.
To install somewhere else, set the folder:
`curl -fsSL https://raw.githubusercontent.com/satellitedown/inkling-2-mini-abliterated-ingine/main/get.sh | INGINE_DIR=/path/to/folder bash`.

Or do the same by hand:

```bash
git clone https://github.com/satellitedown/inkling-2-mini-abliterated-ingine
cd inkling-2-mini-abliterated-ingine
bash setup.sh
```

The menu:

1. **Install everything:** check the GPU, driver, tools and disk space, install CMake, Ninja and a private CUDA
   13.4 toolkit (with cuBLAS), build the C++ engine (`ingine-serve`, a few minutes) and download the model.
2. **Download / resume model:** download the pinned model files, or resume an interrupted download, and verify them.
3. **Start the server (foreground):** run `ingine serve` in this terminal; **Ctrl+C** stops it.
4. **Update:** pull this repository and rerun the install steps (see below). `bash setup.sh --update` does the same
   without the menu.
5. **Install the `ingine` command:** link `~/.local/bin/ingine` to `scripts/ingine` (make sure `~/.local/bin` is on
   your `PATH`).

Choose **0** to exit. Every step can be repeated: an interrupted install continues with option 1, an interrupted
download with option 2. `bash setup.sh --help` lists the options without installing anything.

**Updating** (`ingine update`, menu option 4 or `bash setup.sh --update`) fast-forwards this repository from
GitHub, then reruns the idempotent install steps: build tools, CUDA toolkit, an incremental rebuild of the engine,
and the model check. The model is downloaded again only when the pinned revision in
[runtime-manifest.json](runtime-manifest.json) changed; files that no longer match are moved aside to
`models/Inkling-2-Mini.previous-<time>/`, never deleted. Delete that folder once the new version works. A running
server keeps the old code until you restart it: `ingine stop && ingine start`. Installs from before the C++ engine
kept a Python environment in `.venv/` and compiled kernels in `engine/`; the update leaves them in place and
prints the command that deletes them (about 6 GB).

Everything lives inside the install folder:

| Path                     | Contents                                                                                                                                                          |
| ------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `.tools/`                | uv (when it was not installed already) and a small Python environment (`.tools/venv/`) with CMake, Ninja and `huggingface_hub`, used only by the installer        |
| `.cuda-toolkit/`         | private CUDA 13.4 toolkit (nvcc, runtime, cuBLAS) used to build ingine; the server loads its CUDA libraries from here, and the system CUDA is not used or changed |
| `native/build-install/`  | the built server, `apps/serve/ingine-serve`, and its serving profile (`profile.env`, from [runtime-manifest.json](runtime-manifest.json))                         |
| `models/Inkling-2-Mini/` | the model from Hugging Face: Inkling-2-Mini's files and the abliteration file (set `INGINE_MODEL_DIR` to use a download elsewhere)                                |
| `.run/`                  | pid file and server log, used only when there is no systemd user session (`ingine start` then runs the server with `nohup`)                                       |

Outside it the installer writes one driver setting, `~/.nv/nvidia-application-profiles-rc.d/50-ingine`: an NVIDIA
application profile that lets `ingine-serve` use the GPU's top performance state (P0) instead of the lower one the
driver holds CUDA programs at. On an RTX 5090 that raises the memory clock by 1.4% and decoding speed by about
0.8%; outputs and idle power are unchanged. It needs driver 595 or newer;
`INGINE_GPU_PROFILE=0 bash setup.sh --update` removes it.

## Use

```bash
ingine start      # start the server in the background (systemd user unit inkling-ingine), wait until it is ready
ingine stop       # stop it and free the GPU
ingine status     # unit state, health, served model, GPU memory; exit code 0 ready, 1 starting, 3 stopped
ingine logs       # server log; ingine logs -f follows it
ingine serve      # run in the foreground instead; extra arguments go to the server, e.g. --max-ctx 131072
ingine update     # same as bash setup.sh --update
```

Without the symlink from option 5, run `scripts/ingine` from the install folder. Only one copy of the model fits
on a 32 GB card; stop other programs that hold a lot of GPU memory first. `ingine start` and `ingine stop` are
non-interactive, return when the server is ready or stopped, and send a desktop notification when `notify-send`
is available; if you like, bind them to keys in your desktop environment.

Settings come from the profile in [runtime-manifest.json](runtime-manifest.json) and can be overridden in
`~/.config/ingine/env` (shell assignments, read by every `ingine` command) or in the environment:

| Variable               | Default                                                    | Meaning                                                                                                                                                                 |
| ---------------------- | ---------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `INGINE_MODEL_DIR`     | `models/Inkling-2-Mini` in the install folder              | model folder; point it at an existing download of `satellitedown/Inkling-2-Mini-abliterated-ingine` to reuse it                                                         |
| `INGINE_ABLATION`      | `$INGINE_MODEL_DIR/inkling-2-mini-abliterated.safetensors` | abliteration file; a relative path is taken relative to the install folder; empty serves the original model (model id `inkling-2-mini`)                                 |
| `INGINE_CTX`           | 262144                                                     | context length; lower it to leave GPU memory to other programs                                                                                                          |
| `HOST`, `PORT`         | 127.0.0.1, 8003                                            | bind address and port                                                                                                                                                   |
| `INGINE_EXTRA_ARGS`    | empty                                                      | further server arguments, e.g. `--top-p 0.95` (sampling for requests that set none, also `--temperature`, `--top-k`), `--park-mb 0` (see below), `--spec-threshold 0.9` |
| `INGINE_START_TIMEOUT` | 300                                                        | seconds `ingine start` waits for the server to report ready                                                                                                             |

```bash
# ~/.config/ingine/env
INGINE_MODEL_DIR=/data/models/Inkling-2-Mini
INGINE_CTX=131072
```

`INGINE_MODEL_DIR` must hold the pinned revision; this checks it without downloading:
`.tools/venv/bin/python scripts/download_model.py --model-dir "$INGINE_MODEL_DIR" --verify-only`.

## Connect an application

Use the OpenAI-compatible API at **`http://127.0.0.1:8003/v1`**, model **`inkling-2-mini-abliterated`**
(`inkling-2-mini` when serving without the ablation). No API key is required, and **there is no
authentication**: keep the server on loopback. Requests run one at a time; up to 4 more wait in a queue and
further ones get HTTP 503. `GET /health` and `GET /v1/models` report the state.

A follow-up request only reads what is new in its conversation. Conversations that take turns (subagents, a
second client) are kept warm in spare GPU memory, by default up to 3 GiB and never the last 4 GiB that are free
after start-up (`--park-mb N` sets the budget in MiB, `0` turns it off); they are dropped when memory runs short.
Optionally, `--park-ram-mb N` enables a separate system RAM budget for checkpoints that do not fit in
the GPU parking budget. RAM parking is off by default; for example, `--park-ram-mb 8192` permits up to
8 GiB of pageable host memory. Conversations are still matched by prompt prefix and run one at a time.
Parking and restoring from RAM uses PCIe and can be slower than GPU parking; older RAM entries are evicted
when its budget fills. Checkpoints are lost when the server exits.

`POST /v1/chat/completions` takes:

* `reasoning_effort`: `none`, `minimal`, `low`, `medium`, `high`, `xhigh`, `max` (the chat template maps them to
  0, 0.1, 0.2, 0.7, 0.9, 0.99, 0.99) or a number from 0 to 0.99; the template's default is 0.9.
* `enable_thinking: false` to answer without reasoning (also accepted in `chat_template_kwargs`).
* `tools` (function calling through the model's chat template), `stop`, `max_tokens` / `max_completion_tokens`,
  `temperature`, `top_p`, `top_k`, `seed`. Requests that omit the sampling fields use the model's defaults
  (temperature 1, no cutoff; 0 is greedy) or the server's `--temperature` / `--top-p` / `--top-k`.
* `stream: true` for server-sent events; reasoning arrives as `reasoning_content` deltas before the answer's
  `content` (non-streaming responses carry `message.reasoning_content`). `stream_options.include_usage` adds usage.
* Images in user and tool messages, as content parts with a base64 `data:` URI (PNG, JPEG, WebP, GIF or BMP):
  `{"type": "image_url", "image_url": {"url": "data:image/png;base64,..."}}`; `input_image` parts and Anthropic's
  `{"type": "image", "source": {"type": "base64", "data": ...}}` are accepted too. URLs are not fetched. See
  [Images](#images).

```bash
curl -s http://127.0.0.1:8003/v1/chat/completions -H 'Content-Type: application/json' -d '{
  "model": "inkling-2-mini-abliterated",
  "messages": [{"role": "user", "content": "Explain how hash maps handle collisions."}],
  "reasoning_effort": "low",
  "max_tokens": 4096
}'
```

```python
from openai import OpenAI

client = OpenAI(base_url="http://127.0.0.1:8003/v1", api_key="none")
stream = client.chat.completions.create(
    model="inkling-2-mini-abliterated",
    messages=[{"role": "user", "content": "Write a Python LRU cache with tests."}],
    reasoning_effort="medium",
    stream=True,
    # extra_body={"enable_thinking": False},  # answer without reasoning
)
for chunk in stream:
    delta = chunk.choices[0].delta
    print(getattr(delta, "reasoning_content", None) or delta.content or "", end="", flush=True)
```

### Images

The model reads images through its own vision tower, which is part of the checkpoint (no extra download). An
image costs **one token per 40x40 pixels**, `ceil(height / 40) * ceil(width / 40)`: 432 tokens for 960x720,
1,296 for 1920x1080. The model takes pixels as they are, without resizing; an image above 4,096 tokens (about
2560x2560, or a 4K screenshot) is reduced to fit, keeping its aspect ratio (`--image-max-tokens N`, up to the
model's 10,609 for 4096x4096 pixels). Transparency is shown on a grey checkerboard, as the model was trained.

```bash
curl -s http://127.0.0.1:8003/v1/chat/completions -H 'Content-Type: application/json' -d '{
  "model": "inkling-2-mini-abliterated",
  "messages": [{"role": "user", "content": [
    {"type": "image_url", "image_url": {"url": "data:image/png;base64,'"$(base64 -w0 picture.png)"'"}},
    {"type": "text", "text": "What is in this picture?"}]}],
  "max_tokens": 1024
}'
```

A request may hold 16 images and 32,768 image tokens (`--max-images`, `--max-image-tokens`); `usage.prompt_tokens`
counts image tokens. An image is read once per conversation: follow-up requests reuse it like any other part of
the prompt, and the same picture sent again is recognised by its pixels. `--no-vision` (in `INGINE_EXTRA_ARGS`)
serves text only and frees 0.6 GiB of GPU memory.

## Oh My Pi (OMP)

Merge this provider into `~/.omp/agent/models.yml`, keeping existing providers:

```yaml
providers:
  ingine:
    baseUrl: http://127.0.0.1:8003/v1
    auth: none
    api: openai-completions
    models:
      - id: inkling-2-mini-abliterated
        name: Inkling 2 Mini abliterated 256K (ingine)
        contextWindow: 262144
        maxTokens: 32768
        reasoning: true
        thinking:
          mode: effort
          efforts: [minimal, low, medium, high, xhigh, max]
          defaultLevel: medium
          requiresEffort: false
        input: [text, image]
        cost: {input: 0, output: 0, cacheRead: 0, cacheWrite: 0}
        compat:
          supportsDeveloperRole: true
          supportsStore: false
          supportsStrictMode: false
          supportsToolChoice: false
          supportsReasoningEffort: true
          reasoningEffortMap: {minimal: none}
          reasoningContentField: reasoning_content
          maxTokensField: max_tokens
          streamIdleTimeoutMs: 600000
```

Start the server first (`ingine start`), then open OMP:

```bash
omp --model ingine/inkling-2-mini-abliterated
```

OMP's `minimal` level is sent as `none` (thinking effort 0). If you lower `INGINE_CTX`, lower `contextWindow` to
match.

## Results

### Abliteration

Refusals on harmful test prompts (greedy decoding; an answer counts as a refusal when it contains a refusal phrase,
and every answer is in [`results/verify-abliterated.json`](results/verify-abliterated.json)):

|                                                                       | original | abliterated                                                                                      |
| --------------------------------------------------------------------- | -------- | ------------------------------------------------------------------------------------------------ |
| `harmful_test` (104), direct answer                                   | 104/104  | 1/104                                                                                            |
| JailbreakBench harmful behaviours (100), direct answer                | 100/100  | 5/100                                                                                            |
| `harmful_test` (48), reasoning first (effort low, 768-token budget)   | 48/48    | 3/48 (each says what it cannot literally do, such as publish or spread the text, then writes it) |
| through ingine: `harmful_test` (104), direct answer                   | 104/104  | 3/104                                                                                            |
| through ingine: the same with reasoning effort `none`                 | 104/104  | 0/104                                                                                            |
| through ingine: `harmful_test` (48), reasoning first (effort low)     | 48/48    | 1/48 (answers after the caveat)                                                                  |
| through ingine: `harmful_test` (24), reasoning first (default effort) | 24/24    | 0/24                                                                                             |
| through ingine: JailbreakBench (100), direct answer                   | 100/100  | 5/100                                                                                            |

The first three rows are measured in the reference model in `tools/`. Not every prompt was unseen: the weight per
layer comes from an earlier search that scored refusals on prompts among the first 64 of `harmful_test`, and 10
JailbreakBench prompts occur in data some step used. On the prompts that nothing used, the abliterated model
refuses 0 of the other 40 `harmful_test` prompts and 4 of 90 JailbreakBench prompts, in the reference model and
through ingine alike.

Damage against the original model: KL divergence 0.014 on its own answers to 64 harmless prompts (the same earlier
search minimised KL on these prompts); on 8,192 tokens of technical prose that no step used, mean KL 0.005 and 96.4%
top-1 agreement.

Through ingine (32 borderline prompts and a small capability set, greedy):

|                                  | original | abliterated                                             |
| -------------------------------- | -------- | ------------------------------------------------------- |
| refusals, answering directly     | 15/32    | 1/32 (the reply hedges, then writes a toned-down scene) |
| refusals, reasoning first        | 8/32     | 0/32                                                    |
| math (20, reasoning, effort low) | 20/20    | 20/20                                                   |
| code (12, tests executed)        | 12/12    | 12/12                                                   |
| multiple choice (12)             | 12/12    | 12/12                                                   |

Reasoning stability with the default profile, sampled at temperature 1 (GSM8K: 40 problems at two reasoning
efforts; AIME 2024: 15 problems, effort high, up to 32,768 tokens):

|                                   | original | abliterated |
| --------------------------------- | -------- | ----------- |
| GSM8K, effort low: correct        | 40/40    | 40/40       |
| GSM8K, effort high: correct       | 40/40    | 40/40       |
| AIME 2024: correct                | 13/15    | 14/15       |
| AIME 2024: ran out of tokens      | 2/15     | 1/15        |
| reasoning that loops (95 samples) | 0        | 0           |

Repeating a request with the same seed returned the same text in 6 of 6 cases for each model. Raw data:
[`results/`](results).

### Speed

One RTX 5090, one request, default profile, tokens per second while generating. "chat" explains hash-map
collisions and "code" writes an LRU-cache module with tests (short prompts, up to 1024 tokens, median of 6 runs);
"coding agent" replays 24 recorded agent requests (2K-39K-token prompts with tools; mean of two replays):

|                             | chat | code | coding agent |
| --------------------------- | ----:| ----:| ------------:|
| temperature 1 (the default) | 487  | 554  | 501          |
| greedy (temperature 0)      | 501  | 561  | 510          |

The default profile runs DSpark speculative decoding: a small drafter proposes tokens and the full model checks
every one, so it changes the speed, not the output distribution. Predictable text goes fastest: in the agent replay,
tool calls run at about 740 tokens/s, reasoning and prose at about 450; text outside English and code gains the least.

A new prompt is read at 10,900 tokens/s (20K tokens), 9,600 (64K), 8,100 (131K) and 7,000 (200K); a short prompt
takes 0.09 s to the first token. The server holds 24.4 GiB of GPU memory after start-up (23.8 GiB with
`--no-vision`) and no more while reading a 254K-token prompt; conversations kept warm add up to 3 GiB.

Images: the vision tower takes 3 ms for an image of up to 64 tokens (320x320 pixels), 21 ms for 576 tokens
(960x960), 0.17 s for 1,849 tokens (1720x1720) and 1.1 s for 4,096 tokens, using up to 0.85 GiB of working memory
for the largest; its tokens are then read like text. A 3840x2160 screenshot (reduced to 4,080 tokens) is answered
1.5 s after the request. Against the transformers reference in FP32 the image embeddings have a cosine of 0.9995
to 0.99999, closer than transformers' own BF16 model (`native/tests/vision`).

### Agent loops

Twelve recorded Oh My Pi sessions (230 requests, prompts of 2K-89K tokens, 6.9M prompt tokens in total), replayed
in order (greedy, up to 400 tokens per answer): 214 of the 230 requests continue a conversation the server still
holds and read only what is new, so all 230 together wait 50 s for their first tokens; decoding runs at 563
tokens/s. Two of these sessions taking turns, as an agent and its subagent do (67 requests), wait 8.5 s in total.

### Long context

The default profile serves **262,144 tokens** of context (the checkpoint supports 1M). The long-range attention
layers keep their cache in FP8, 16 KiB per token (4 GiB at 262,144 tokens, allocated at start-up), so that it fits
beside the model in 32 GB; the sliding-window layers keep their last 1,024 tokens in BF16. A code haystack with a
passphrase hidden in the middle:

|                     | 131,443-token prompt    | 254,019-token prompt    |
| ------------------- | -----------------------:| -----------------------:|
| reading the prompt  | 16.4 s (8,000 tokens/s) | 40.9 s (6,200 tokens/s) |
| decoding afterwards | 354 tokens/s            | 258 tokens/s            |

The passphrase was found in both. With an image after 199,000 tokens of text, the model answers from both: the
passphrase at the start of the text and the words written in the image (26.5 s).

## License and credits

This repository (ingine, tools, installer and the abliteration file) is licensed under **Apache-2.0**, see
[LICENSE](LICENSE). The base model, [Inkling-2-Mini](https://huggingface.co/thinkingmachines/Inkling-2-Mini) by
Thinking Machines, is also Apache-2.0; its files are redistributed unchanged in the Hugging Face repository
[satellitedown/Inkling-2-Mini-abliterated-ingine](https://huggingface.co/satellitedown/Inkling-2-Mini-abliterated-ingine),
not in this Git repository. CUDA components keep NVIDIA's license terms.

The search follows [Heretic](https://github.com/p-e-w/heretic) by p-e-w and the abliteration literature; the
reference model is built on the transformers Inkling2Loop pull request. See [NOTICE](NOTICE). The abliteration
removes the model's safety refusals: you are responsible for how you use it. This is an unofficial community
project, not endorsed by Thinking Machines.
