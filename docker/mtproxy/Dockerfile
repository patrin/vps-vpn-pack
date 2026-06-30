FROM debian:bookworm-slim AS builder

RUN apt-get update \
  && apt-get install -y --no-install-recommends build-essential ca-certificates git libssl-dev make zlib1g-dev \
  && git clone --depth 1 https://github.com/TelegramMessenger/MTProxy /src/MTProxy \
  && make -C /src/MTProxy \
  && install -Dm755 /src/MTProxy/objs/bin/mtproto-proxy /out/mtproto-proxy

FROM debian:bookworm-slim

RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates curl \
  && rm -rf /var/lib/apt/lists/*

COPY --from=builder /out/mtproto-proxy /usr/local/bin/mtproto-proxy
COPY entrypoint.sh /entrypoint.sh

RUN chmod +x /entrypoint.sh

VOLUME ["/data"]
ENTRYPOINT ["/entrypoint.sh"]
