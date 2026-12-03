#!/bin/sh
# Downloads $HF_INCLUDE (space-separated paths or globs) from $HF_REPO at
# $HF_REVISION into $TARGET_DIR. Set HF_TOKEN for gated repositories. The
# pip/user cache stays in HOME (/tmp), outside the mounted model tree; the
# metadata in TARGET_DIR/.cache/huggingface is hf's own and must persist.
set -eu
: "${HF_REPO:?Set HF_REPO to a Hugging Face repository id}"
: "${HF_REVISION:?Set HF_REVISION to a tag, branch, or full commit}"
: "${HF_INCLUDE:?Set HF_INCLUDE to space-separated file paths or globs}"
: "${TARGET_DIR:?Set TARGET_DIR to the download destination}"
if [ ! -d "$TARGET_DIR" ]; then
    echo "TARGET_DIR $TARGET_DIR is missing; mount the destination directory" >&2
    exit 1
fi
HOME="${HOME:-/tmp}"
# Regional reachability of the Xet transfer CDN (transfer.xethub.hf.co) is
# uneven; default to the regular HTTPS CDN. Override with HF_HUB_DISABLE_XET=0
# where it is reachable. Explicit timeouts make stalled connections fail with
# a message instead of hanging silently before any progress is shown.
HF_HUB_DISABLE_XET="${HF_HUB_DISABLE_XET:-1}"
HF_HUB_DOWNLOAD_TIMEOUT="${HF_HUB_DOWNLOAD_TIMEOUT:-30}"
HF_HUB_ETAG_TIMEOUT="${HF_HUB_ETAG_TIMEOUT:-30}"
export HF_HUB_DISABLE_XET HF_HUB_DOWNLOAD_TIMEOUT HF_HUB_ETAG_TIMEOUT
echo "fetching ${HF_REPO}@${HF_REVISION}: ${HF_INCLUDE} -> ${TARGET_DIR}"
# set -f keeps * in HF_INCLUDE literal for hf instead of globbing the CWD.
set -f
# One invocation per pattern: huggingface_hub 2.x misreads glob patterns when
# the same --include list also carries literal paths, fetching them verbatim.
for pattern in $HF_INCLUDE; do
    hf download "$HF_REPO" --revision "$HF_REVISION" \
        --include "$pattern" --local-dir "$TARGET_DIR"
done
