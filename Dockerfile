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

WORKDIR /app

# Copy the binary from builder
COPY --from=builder /app/cognix-agent-worker .
# The Go builder image includes the CA bundle; copying it avoids running
# target-architecture commands here (which requires QEMU during cross-builds).
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
USER 10001:10001

ENTRYPOINT ["./cognix-agent-worker"]
