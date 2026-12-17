# Best-effort container for ACE Music V1 Flash — upstream ships no image (v0.3.0).
# Wraps the official checksum-verified Linux CLI; the Python environment and models
# are prepared on FIRST START because model selection is GPU-aware (not at build
# time). Not upstream-supported — see ../README.md.
#
# Base: NVIDIA CUDA runtime image (hard requirement — the vLLM/PyTorch backends
# need the CUDA runtime libs). Version follows the sibling ACE-Step-1.5 image
# convention (CUDA 12.8.1); override with --build-arg CUDA_VERSION=<ver>.
ARG CUDA_VERSION=12.8.1
FROM nvidia/cuda:${CUDA_VERSION}-runtime-ubuntu24.04

ARG ACE_VERSION=v0.3.1
# Checksum mode is decided by ACE_SHA256:
#   empty (default) -> verify against the release's published .sha256, so
#                      bumping ACE_VERSION alone just works
#   non-empty       -> strict pin; you must keep it in sync with ACE_VERSION
ARG ACE_SHA256=

# build-essential: the CUDA runtime base ships no C compiler, but Triton (vLLM's
# kernel compiler) must build the language model's kernels during `acemusic setup`
# and needs a host C compiler + C library headers (see upstream docs/INSTALL.md:
# "setup first checks for a C compiler ... which Triton needs"). gcc/g++/make + headers.
RUN apt-get update && apt-get install -y --no-install-recommends \
        curl \
        ca-certificates \
        build-essential \
    && rm -rf /var/lib/apt/lists/*

# Official CLI program. Verification depends on ACE_SHA256 (see above):
# strict pin when set, otherwise fetch-and-verify against the release's .sha256.
RUN curl -fsSL -o /tmp/acemusic.tar.gz \
        "https://github.com/ACE-Music/ACE-Music-V1-Flash/releases/download/${ACE_VERSION}/acemusic-linux-x86_64.tar.gz" \
    && curl -fsSL -o /tmp/acemusic.tar.gz.sha256 \
        "https://github.com/ACE-Music/ACE-Music-V1-Flash/releases/download/${ACE_VERSION}/acemusic-linux-x86_64.tar.gz.sha256" \
    && ACTUAL=$(sha256sum /tmp/acemusic.tar.gz | awk '{print $1}') \
    && if [ -n "${ACE_SHA256}" ]; then \
         EXPECTED="${ACE_SHA256}"; \
       else \
         EXPECTED=$(awk '{print $1}' /tmp/acemusic.tar.gz.sha256); \
       fi \
    && if [ "${ACTUAL}" != "${EXPECTED}" ]; then \
         echo "sha256 mismatch for ${ACE_VERSION}: got ${ACTUAL}, expected ${EXPECTED}" >&2; \
         exit 1; \
       fi \
    && echo "sha256 verified: ${ACTUAL}" \
    && tar xzf /tmp/acemusic.tar.gz -C /usr/local/bin \
    && chmod +x /usr/local/bin/acemusic \
    && rm -f /tmp/acemusic.tar.gz /tmp/acemusic.tar.gz.sha256

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# /models  ~13 GB of weights (named volume)   /output  finished songs (bind mount)
# /root    Python env + settings (named volume, persists across restarts)
VOLUME ["/models", "/root"]
EXPOSE 23765

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]