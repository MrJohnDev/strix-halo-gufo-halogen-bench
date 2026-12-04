# gufo_Qwen4-35B-A3B_Q4_K_XL

Qwen4-35B-A3B UD-Q4_K_XL on the official
`ghcr.io/gufo-org/toolboxes/gufo-runtime` image. One project, two profiles:

| Profile | What it does |
| --- | --- |
| `download` | One-shot fetch of the quant + sidecars + engram table, then exits. Builds nothing: reuses the `flash-next-downloader:local` image already built at the repository root. |
| `serve` | OpenAI-compatible API on `${API_PORT:-18080}` as `qwen4-35b-a3b-q4`. |

The model (`qwen4exp`): 35B total / 3B active, plus a 20.5B per-layer
n-gram embedding (engram) and a 2B MTP module; native 1,048,576-token
context; text, images, video. Source
[`unsloth/Qwen4-35B-A3B-GGUF`](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF),
revision `3ef64303abd0e81681d257437fc35d1ab0d49519` (HEAD as checked
2026-12-04).

> **Engine support.** v0.39.0 (2026-12-02) predates the model, and neither
> its changelog nor Gufo `main` lists Qwen4 as of 2026-12-04 - until support
> ships, `serve` refuses the checkpoint with an unknown-architecture error.
> `GUFO_RUNTIME_VERSION` defaults to the rolling `edge` channel; once a
> stable release adds Qwen4, pin it.

## Serve parameters

Derived from the Qwen model card, the Unsloth "How to Run Qwen4" guide, and
Gufo's server documentation:

| Flag | Value | Why |
| --- | --- | --- |
| `--context` | `1048576` | Native 1M context. 3 of every 4 layers are Gated DeltaNet with constant recurrent state, and the sparse-attention indexer reads a budget of 512 blocks / 2,048 tokens per query, so the cache at full length stays affordable on 128 GB. If the state pool for three sessions fails to fit, halve this before cutting sessions. |
| `--max-tokens` | `393216` | Qwen's recommended output budget within the 1M window: 262,144 reasoning + 131,072 final response. |
| `--reasoning-budget` | `262144` | Server default forced reasoning cutoff (Gufo `docs/server.md`); per-request `reasoning_budget_tokens` overrides. |
| `--think on` + `--reasoning-effort high` | | Hybrid thinking model, default effort `high`. Requests may send `reasoning_effort` `xhigh`/`high`/`low`/`off`; keep it constant across a conversation (it is part of the prompt). |
| `--temperature 1.0 --top-p 0.95 --top-k 20` | | Model-card thinking-mode sampling; `min_p 0.0`, `presence_penalty 0.0`, `repetition_penalty 1.0` are engine defaults. Non-thinking mode (`temperature 0.7`, `top_p 0.8`, `presence_penalty 1.5`, `enable_thinking: false`) is a per-request setting. `preserve_thinking` is on by default. |
| `--speculative mtp --draft-tokens 2` | | Unsloth: 1.2-1.35x decode at depths 1-2, depths 3-4 **slower than 2** (acceptance ~0.89/0.68/0.5). Every Qwen4 quant embeds its MTP head; the repo's separate `MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf` is passed the way the Flash-Next project passes its shared head - Gufo's Qwen4 page will settle which is canonical. |

## Model directory

`MODELS_DIR` defaults to the Qwen4 repository tree, shared with
`gufo_Qwen4-35B-A3B_Q6_K_XL` (each project's `download` fetches only its
own quant subdirectory):

```text
qwen4-35b-a3b/
├── UD-Q4_K_XL/          # 2 shards, 36.2 GB: 24.7 GB weights + 11.5 GB IQ4_NL engram
│   └── ...
├── MTP/
│   └── mtp-Qwen4-35B-A3B-Q8_0.gguf   # 2.0 GB
├── engram/
│   ├── Qwen4-35B-A3B-engram-Q8_0.gguf_file   # 21.8 GB table upgrade
│   └── set_split.py
└── mmproj-BF16.gguf     # 0.9 GB
```

### The engram files

Every quant's second shard holds only the 20.5B-value per-layer n-gram
embedding table, so serving works without the `engram/` files. The
downloaded Q8_0 table is Unsloth's example upgrade for UD-Q4_K_XL (KLD vs
BF16 0.0325 vs 0.0334 for the shipped IQ4_NL); llama.cpp loads it with
`--ple`, and without `--ple` support you stamp it as file 2 of 2 and
replace the shard:

```bash
python engram/set_split.py engram/Qwen4-35B-A3B-engram-Q8_0.gguf_file 2 2
mv engram/Qwen4-35B-A3B-engram-Q8_0.gguf_file \
   UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf
```

Keep a copy of the original shard (or re-download it) before swapping. The
table is streamed as a weight (CPU/SSD in llama.cpp via
`-ot per_layer_token_embd`); Gufo's engine manages that itself on Strix
Halo.

## Run

```bash
cd gufo_Qwen4-35B-A3B_Q4_K_XL
cp example.env .env          # paths, IDs, GUFO_RUNTIME_VERSION
mkdir -p "$MODELS_DIR"

# One time, from the repository root, if the fetcher image is missing:
#   docker compose --profile download-gufo build download-gufo

docker compose --profile download up    # resumable
docker compose --profile serve up -d
curl --fail http://127.0.0.1:18080/ready
```

`['text', 'image']` from `/v1/models` confirms the vision sidecar loaded.
Model id for requests: `qwen4-35b-a3b-q4`. Release the model memory
(`docker compose --profile serve down`) before starting another project;
they share the API port and the accelerator.
