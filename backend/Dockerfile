# Build context is the repo root (render.yaml: dockerfilePath ./backend/Dockerfile).
FROM rust:1-slim-bookworm AS builder
WORKDIR /app
COPY backend/Cargo.toml backend/Cargo.lock ./
# Cache dependencies in their own layer.
RUN mkdir src && echo 'fn main() {}' > src/main.rs && touch src/lib.rs \
    && cargo build --release && rm -rf src
COPY backend/src ./src
COPY backend/migrations ./migrations
RUN touch src/main.rs src/lib.rs && cargo build --release

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --uid 1000 --create-home app
COPY --from=builder /app/target/release/maybe-backend /usr/local/bin/maybe-backend
USER app
EXPOSE 3000
# Migrations are embedded in the binary and run at startup.
CMD ["maybe-backend"]
