FROM python:3.12-slim

# ── System dependencies ───────────────────────────────────────────────────────
#   ffmpeg               — audio extraction for yt-dlp (--extract-audio)
#   libchromaprint-tools — fpcalc binary for Chromaprint fingerprint verification
RUN apt-get update && apt-get install -y --no-install-recommends \
        ffmpeg \
        libchromaprint-tools \
    && rm -rf /var/lib/apt/lists/*

# ── Install uv ────────────────────────────────────────────────────────────────
COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv

WORKDIR /app

# ── Python dependencies (cached layer — only re-runs when lock file changes) ──
COPY pyproject.toml uv.lock* ./
RUN uv sync --frozen --no-dev

# ── spotdl — installed as an isolated tool to avoid uvicorn version conflicts ──
RUN uv tool install spotdl

# ── Application code ──────────────────────────────────────────────────────────
COPY . .

# ── Runtime environment ───────────────────────────────────────────────────────
ENV LIBRARY_PATH=/music \
    DATA_PATH=/data \
    PATH="/app/.venv/bin:/root/.local/bin:$PATH"

# ── Startup entrypoint (creates required directories before server launches) ──
RUN chmod +x /app/entrypoint.sh

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/dashboard')" || exit 1

ENTRYPOINT ["/app/entrypoint.sh"]
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
