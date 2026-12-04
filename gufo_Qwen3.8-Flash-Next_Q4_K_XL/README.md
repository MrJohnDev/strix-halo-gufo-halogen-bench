# gufo_Qwen3.8-Flash-Next_Q4_K_XL

Qwen3.8 Flash-Next UD-Q4_K_XL on the official
`ghcr.io/gufo-org/toolboxes/gufo-runtime` image, with the measured settings
from the repository-root comparison. One project, two profiles:

| Profile | What it does |
| --- | --- |
| `download` | One-shot fetch of the model tree, then exits. Builds nothing: reuses the `flash-next-downloader:local` image already built at the repository root. |
| `serve` | OpenAI-compatible API on `${API_PORT:-18080}` as `qwen3.8-flash-next`. |

The image tag comes from `GUFO_RUNTIME_VERSION` in `.env`; `0.39.0` is the
release this model was validated on.

## Model directory

`MODELS_DIR` layout (source
[`unsloth/Qwen3.8-Flash-Next-GGUF`](https://huggingface.co/unsloth/Qwen3.8-Flash-Next-GGUF),
revision `f5d175de2cf7f720d45d6064019a81fcf056e986` - the root README's pin):

```text
qwen3.8-flash-next-q4-k-xl/
├── UD-Q4_K_XL/                                  # 4 shards
├── MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf
└── mmproj-BF16.gguf
```

The repository also publishes `UD-Q6_K_XL` (6 shards, ~169 GB); those
weights do not fit this 128 GB host, so they are not fetched or served here.

## Run

```bash
cd gufo_Qwen3.8-Flash-Next_Q4_K_XL
cp example.env .env          # paths and IDs
mkdir -p "$MODELS_DIR"       # after sourcing .env, or type the path

# One time, from the repository root, if the fetcher image is missing:
#   docker compose --profile download-gufo build download-gufo

# run (not up) gives the downloader a TTY, so the progress bars render
docker compose --profile download run --rm download   # resumable
docker compose --profile serve up -d
curl --fail http://127.0.0.1:18080/ready
```

`['text', 'image']` from `/v1/models` confirms the vision sidecar loaded:

```bash
curl -s http://127.0.0.1:18080/v1/models \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"][0]["architecture"]["input_modalities"])'
```

Model id for requests: `qwen3.8-flash-next`. Release the model memory
(`docker compose --profile serve down`) before starting one of the Qwen4
projects; they share the API port and the accelerator.
