# Build stage
FROM golang:1.27.3-alpine AS builder

# VERSION is stamped into the binary via -ldflags="-X main.Version=...".
# CI passes the release tag (or commit SHA) here so the value reported by
# `cognix_worker_info{version=...}` matches the published Docker tag. Local
# builds without --build-arg fall back to "dev" to match the source default.
ARG VERSION=dev

WORKDIR /app

COPY go.mod go.sum ./
RUN go mod download

COPY . .

RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-X main.Version=${VERSION}" -o cognix-agent-worker .

# Runtime stage
FROM alpine:3.22

# Install ca-certificates for HTTPS connections and create a non-root runtime user.
# Explicitly pin openssl>=3.5.8-r0 (fixes CVE-2026-63073 / CVE-2026-75803, was
# 3.5.7-r0) since alpine:3.22 is a rolling tag and the base image layer alone
# may not yet carry the fix.
RUN apk --no-cache add ca-certificates "openssl>=3.5.8-r0" \
    && addgroup -S cognix \
    && adduser -S -D -u 10001 -G cognix cognix

WORKDIR /app

# Copy the binary from builder
COPY --from=builder /app/cognix-agent-worker .
USER cognix

ENTRYPOINT ["./cognix-agent-worker"]
