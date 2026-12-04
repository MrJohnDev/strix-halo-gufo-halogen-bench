# gufo_Qwen4-35B-A3B_Q6_K_XL

Qwen4-35B-A3B UD-Q6_K_XL on the official
`ghcr.io/gufo-org/toolboxes/gufo-runtime` image. One project, two profiles:

| Profile | What it does |
| --- | --- |
| `download` | One-shot fetch of the quant + sidecars + BF16 engram table, then exits. Builds nothing: reuses the `flash-next-downloader:local` image already built at the repository root. |
| `serve` | OpenAI-compatible API on `${API_PORT:-18080}` as `qwen4-35b-a3b-q6`. |

The model (`qwen4exp`): 35B total / 3B active, plus a 20.5B per-layer
n-gram embedding (engram) and a 2B MTP module; native 1,048,576-token
context; text, images, video. Source
[`unsloth/Qwen4-35B-A3B-GGUF`](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF),
revision `3ef64303abd0e81681d257437fc35d1ab0d49519` (HEAD as checked
2026-12-04).

> **Engine support.** `example.env` pins `GUFO_RUNTIME_VERSION=0.39.0`,
> the latest release (2026-12-02), but that build predates the model:
> `serve` refuses the checkpoint with an unknown-architecture error.
> Gufo `main` does support `qwen4exp` (checked 2026-12-04, inside the
> Flash-Next module: native `per_layer_token_embd` engram weights and an
> MTP draft sidecar), so set `GUFO_RUNTIME_VERSION=edge` to run this model
> today, then pin the first release that contains it.

Q6 vs Q4 (Unsloth quant sweep): KLD vs BF16 0.0247 vs 0.0375, accuracy
94.9% vs 95.0% - within noise of each other and of BF16, at equal decode
speed on other hardware. Q6 buys precision margin, not benchmark wins; this
project exists so you can measure that here.

## Serve parameters

Identical to [`gufo_Qwen4-35B-A3B_Q4_K_XL`](../gufo_Qwen4-35B-A3B_Q4_K_XL/README.md#serve-parameters)
except for the quant path and the served name:

| Flag | Value | Why |
| --- | --- | --- |
| `--context` | `1048576` | Native 1M context. 3 of every 4 layers are Gated DeltaNet with constant recurrent state, and the sparse-attention indexer reads a budget of 512 blocks / 2,048 tokens per query, so the cache at full length stays affordable on 128 GB. If the state pool for three sessions fails to fit, halve this before cutting sessions. |
| `--max-tokens` | `393216` | Qwen's recommended output budget within the 1M window: 262,144 reasoning + 131,072 final response. |
| `--reasoning-budget` | `262144` | Server default forced reasoning cutoff (Gufo `docs/server.md`); per-request `reasoning_budget_tokens` overrides. |
| `--think on` + `--reasoning-effort high` | | Hybrid thinking model, default effort `high`. Requests may send `reasoning_effort` `xhigh`/`high`/`low`/`off`; keep it constant across a conversation (it is part of the prompt). |
| `--temperature 1.0 --top-p 0.95 --top-k 20` | | Model-card thinking-mode sampling; `min_p 0.0`, `presence_penalty 0.0`, `repetition_penalty 1.0` are engine defaults. Non-thinking mode (`temperature 0.7`, `top_p 0.8`, `presence_penalty 1.5`, `enable_thinking: false`) is a per-request setting. `preserve_thinking` is on by default. |
| `--speculative mtp --draft-tokens 2` | | Unsloth: 1.2-1.35x decode at depths 1-2, depths 3-4 **slower than 2** (acceptance ~0.89/0.68/0.5). Every Qwen4 quant embeds its MTP head; the repo's separate `MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf` is passed the way the Flash-Next project passes its shared head - Gufo's Qwen4 page will settle which is canonical. |

## Model directory

`MODELS_DIR` is this project's own tree, named after the quant it serves
(`gufo_Qwen4-35B-A3B_Q4_K_XL` keeps a separate `...-q4-k-xl`):

```text
qwen4-35b-a3b-q6-k-xl/
├── UD-Q6_K_XL/          # 2 shards, 52.2 GB: 30.4 GB weights + 21.8 GB Q8_0 engram
│   └── ...
├── MTP/
│   └── mtp-Qwen4-35B-A3B-Q8_0.gguf   # 2.0 GB
├── engram/
│   ├── Qwen4-35B-A3B-engram-BF16.gguf_file   # 41.0 GB lossless table upgrade
│   └── set_split.py
└── mmproj-BF16.gguf     # 0.9 GB
```

### The engram files

Every quant's second shard holds only the 20.5B-value per-layer n-gram
embedding table (`per_layer_token_embd.weight`), so serving works without
the `engram/` files. UD-Q6_K_XL already ships the Q8_0 table, so a Q8_0
swap file would be a byte-identical 21.8 GB download; the only upgrade for
this quant is the **lossless BF16** table, and it costs ~19 GB more
resident memory than the shipped Q8_0.

The `download` profile applies it automatically after a successful fetch:

```bash
python engram/set_split.py engram/Qwen4-35B-A3B-engram-BF16.gguf_file 2 2
cp engram/Qwen4-35B-A3B-engram-BF16.gguf_file \
   UD-Q6_K_XL/Qwen4-35B-A3B-UD-Q6_K_XL-00002-of-00002.gguf  # via .tmp + rename
```

The shipped shard is kept next to it as `...00002-of-00002.gguf.original`
and the table file stays in `engram/`, so re-running the profile re-heals
the swap even after hf notices the mismatched shard and re-downloads the
original. `ENGRAM_SWAP=off` in `.env` skips all of this (the shipped Q8_0
is the sensible default if the BF16 table does not fit alongside three
1M-context sessions); to revert for good, set that first and then move the
`.original` back over the shard. Drop the `engram/` patterns from
`HF_INCLUDE` to also skip the 41 GB download. The engine treats the table
as an ordinary weight (llama.cpp would stream it from CPU/SSD with
`-ot per_layer_token_embd`; Gufo's engine manages that itself on Strix
Halo).

## Run

```bash
cd gufo_Qwen4-35B-A3B_Q6_K_XL
cp example.env .env          # paths, IDs, GUFO_RUNTIME_VERSION
mkdir -p "$MODELS_DIR"

# One time, from the repository root, if the fetcher image is missing:
#   docker compose --profile download-gufo build download-gufo

# run (not up) gives the downloader a TTY, so the progress bars render
docker compose --profile download run --rm download   # resumable, swaps the engram after
docker compose --profile serve up -d
curl --fail http://127.0.0.1:18080/ready
```

`['text', 'image']` from `/v1/models` confirms the vision sidecar loaded.
Model id for requests: `qwen4-35b-a3b-q6`. Release the model memory
(`docker compose --profile serve down`) before starting another project;
they share the API port and the accelerator.
