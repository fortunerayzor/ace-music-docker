# ace-music-docker

Unofficial Docker wrapper for [ACE Music V1 Flash](https://github.com/ACE-Music/ACE-Music-V1-Flash) —
open-weight, local song generation (lyrics + vocals + instrumentation) that streams whole songs
faster than they play on a single NVIDIA GPU, down to 8 GB of VRAM.

ACE Music ships no official container image. This repo packages the project's checksum-verified
release CLI into a reproducible image: CUDA runtime base, first-run environment setup, model
download, and the web page + HTTP API service.

**Not affiliated with the ACE Music team.** All the actual software is upstream; this repo is
packaging only. If you'd rather not use Docker, upstream's one-line installer works natively too:

```sh
curl -fsSL https://github.com/ACE-Music/ACE-Music-V1-Flash/releases/latest/download/install.sh | sh
```

## Requirements

- NVIDIA GPU with 8 GB+ VRAM (10 GB+ recommended; see upstream `docs/INSTALL.md`)
- Linux, NVIDIA driver R570+ (CUDA 12.8)
- Docker Engine + Compose v2 and the NVIDIA Container Toolkit
- ~13 GB disk for models and the Python environment

## Quick start

```sh
git clone https://github.com/fortunerayzor/ace-music-docker.git
cd ace-music-docker
docker compose up -d --build
docker compose logs -f        # first run: Triton kernel compile + ~13 GB download — be patient
```

Then open **http://localhost:23765** on the machine running Docker.
Songs are written to `./output/`.

## Remote access — SSH tunnel

The service hard-binds to loopback and only answers `Host: localhost` requests, so the compose
file uses host networking and you tunnel to it from wherever your browser is:

```sh
ssh -N -L 23765:localhost:23765 user@your-gpu-machine
# then open http://localhost:23765
```

No `ACEMUSIC_ALLOWED_HOSTS` fiddling needed — that variable is only for reverse proxies. Keeping
the tunnel on `localhost` also preserves live browser playback (the audio worklet requires
`https` or `localhost`).

If port 23765 is busy on the host, the service takes the next free port up to 23784;
`docker compose exec flash acemusic ps` prints the address actually in use.

## Configuration

Copy `.env.example` to `.env` and adjust (all values optional):

| Variable | Default | Meaning |
|---|---|---|
| `ACE_VERSION` | `v0.3.1` | Release to package. Bump it alone — the build verifies the archive against the release's own published `.sha256` |
| `ACE_SHA256` | *(empty)* | Optional strict supply-chain pin: the archive hash must match this |
| `CUDA_VERSION` | `12.8.1` | Base image `nvidia/cuda:<ver>-runtime-ubuntu24.04` |
| `ACEMUSIC_PORT` | `23765` | Service port |

**What the build downloads, and what `ACE_SHA256` must match.** The Dockerfile fetches one
release asset — `acemusic-linux-x86_64.tar.gz`, the Linux x86_64 CLI archive (a `.tar.gz`
wrapping a single `acemusic` binary) — from
`https://github.com/ACE-Music/ACE-Music-V1-Flash/releases/download/<ACE_VERSION>/acemusic-linux-x86_64.tar.gz`,
along with its published `acemusic-linux-x86_64.tar.gz.sha256` sidecar. `ACE_SHA256` must be the
SHA-256 of that **tarball itself** — the `.tar.gz` file, *not* the extracted `acemusic` binary —
i.e. the same value the release lists in `acemusic-linux-x86_64.tar.gz.sha256`. Leave it empty
(default) and the build downloads that published checksum and verifies against it; set it only for
a strict pin you maintain yourself.

For GPUs under 10 GB VRAM, uncomment `ACEMUSIC_LOW_VRAM=1` in the compose file (INT8 language
model). For 8 GB cards, also add `--staged` to the serve command in `entrypoint.sh`.

## Files

- `Dockerfile` — CUDA runtime base + checksum-verified release CLI. Includes `build-essential`
  on purpose: Triton (vLLM's kernel compiler) builds the language model's kernels during first-run
  setup and needs a host C compiler, which the runtime base lacks. **First start is slower** for
  that reason; later runs reuse the cached build.
- `entrypoint.sh` — `acemusic setup` → `acemusic download` → `acemusic serve`. Idempotent;
  an interrupted model download resumes on re-run.
- `docker-compose.yml` — host networking, GPU reservation, named volumes for models/state,
  `./output` bind mount.
- `output/` — generated songs (contents gitignored).

## Data & volumes

- `flash-models` — downloaded models; survives rebuilds
- `flash-home` — CLI state and caches
- `./output` — songs. The container writes as root; fix ownership once with
  `sudo chown -R $USER:$USER output`

## License

MIT — see [LICENSE](LICENSE).