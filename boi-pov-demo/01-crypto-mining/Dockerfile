# Well-known crypto-miner binary (XMRig) on a minimal base.
# Pulls the official signed release from github.com/xmrig/xmrig — nothing hidden.
FROM debian:12-slim

ARG XMRIG_VERSION=6.21.3
RUN apt-get update && apt-get install -y --no-install-recommends curl ca-certificates xz-utils \
    && curl -fsSL -o /tmp/xmrig.tar.gz \
       "https://github.com/xmrig/xmrig/releases/download/v${XMRIG_VERSION}/xmrig-${XMRIG_VERSION}-linux-x64.tar.gz" \
    && tar -xf /tmp/xmrig.tar.gz -C /opt \
    && ln -s /opt/xmrig-${XMRIG_VERSION}/xmrig /usr/local/bin/xmrig \
    && rm -f /tmp/xmrig.tar.gz \
    && apt-get purge -y curl xz-utils && apt-get autoremove -y && rm -rf /var/lib/apt/lists/*

# Dummy pool + wallet — the handshake attempt is all we need to trigger detection.
ENTRYPOINT ["xmrig", "--url=pool.demo.invalid:3333", "--user=DEMOWALLET", "--coin=monero", "--threads=1", "--no-color"]
