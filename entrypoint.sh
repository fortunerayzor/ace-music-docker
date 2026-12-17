#!/bin/sh
# ACE Music V1 Flash container entrypoint.
# First start: prepare the Python environment and download the models for this
# GPU. Both commands are idempotent; an interrupted download resumes on re-run.
set -e

acemusic setup

acemusic download --models /models

# Foreground service: web page + HTTP API on port 23765 (docs/CLI.md).
# Songs are written to /output (bind-mounted to ./output on the host).
exec acemusic serve --port "${ACEMUSIC_PORT:-23765}" --models /models --out /output