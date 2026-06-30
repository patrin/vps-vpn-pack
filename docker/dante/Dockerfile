FROM debian:bookworm-slim

RUN apt-get update \
  && apt-get install -y --no-install-recommends dante-server iproute2 passwd \
  && rm -rf /var/lib/apt/lists/*

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
