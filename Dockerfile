# ── Stage 1: builder ──────────────────────────────────────────────────────────
FROM python:3.12-slim AS builder

WORKDIR /build

# Install dependencies into an isolated prefix so we can copy them cleanly
COPY app/requirements.txt .
RUN pip install --upgrade pip \
 && pip install --prefix=/install --no-cache-dir -r requirements.txt


# ── Stage 2: runtime ──────────────────────────────────────────────────────────
FROM python:3.12-slim AS runtime

# Security: create a non-root user/group
RUN groupadd --gid 1001 appgroup \
 && useradd  --uid 1001 --gid appgroup --no-create-home appuser

WORKDIR /app

# Copy only the installed packages from the builder stage
COPY --from=builder /install /usr/local

# Copy application source
COPY app/ .

# Drop all capabilities and run as non-root
USER appuser

# Expose the application port
EXPOSE 8000

# Pass the version in at build time; falls back to "dev" if not supplied
ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION}

# Use exec form to ensure signals are forwarded correctly
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
