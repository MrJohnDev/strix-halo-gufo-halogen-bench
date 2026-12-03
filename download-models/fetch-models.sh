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
# set -f keeps * in HF_INCLUDE literal for hf instead of globbing the CWD.
set -f
# One invocation per pattern: huggingface_hub 2.x misreads glob patterns when
# the same --include list also carries literal paths, fetching them verbatim.
for pattern in $HF_INCLUDE; do
    hf download "$HF_REPO" --revision "$HF_REVISION" \
        --include "$pattern" --local-dir "$TARGET_DIR"
done
