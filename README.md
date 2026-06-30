# vpn-pack

Docker-first VPS bootstrap for a small proxy/VPN pack:

- Telegram MTProxy
- 3x-ui
- Squid HTTP proxy
- Dante SOCKS proxy

Target OS: fresh Debian/Ubuntu VPS with Docker and `systemd`.

## Quick Start

```bash
sudo apt-get update
sudo apt-get install -y git curl
git clone <this-repo-url> vpn-pack
cd vpn-pack
sudo ./install.sh
```

`sudo ./install.sh` now means Docker mode. It will:

- create `.env` from `.env.example` if needed
- generate missing passwords/secrets
- install `docker.io` and `docker-compose-plugin` from the OS repository if needed
- run `docker compose up -d --build`
- write a final connection file with all URLs and credentials

## Configuration

Edit `.env` before or after the first run:

```bash
nano .env
sudo ./install.sh
```

Important values:

```bash
SERVER_HOST=
RESULT_FILE=vpn-pack-result.txt
MTPROXY_PORT=443
XUI_PORT=2053
XUI_USERNAME=
XUI_PASSWORD=
SQUID_PORT=3128
SQUID_USER=proxy
SQUID_PASSWORD=
DANTE_PORT=1080
DANTE_USER=socks
DANTE_PASSWORD=
DANTE_EXTERNAL_INTERFACE=
```

If `SQUID_PASSWORD`, `DANTE_PASSWORD`, `MTPROXY_SECRET`,
`XUI_INIT_WEB_BASE_PATH`, `XUI_USERNAME`, or `XUI_PASSWORD` is empty,
`install.sh` generates it.

`SERVER_HOST` can be a public IP or domain. If it is empty, the installer tries
to detect the public IP and saves it to `.env`.

## Result File

After a successful run, the installer writes `vpn-pack-result.txt` by default.
The file is chmod `600` and contains:

- MTProxy links
- 3x-ui admin URL, username, and password
- ready-to-use HTTP proxy URL
- ready-to-use SOCKS5 proxy URL

## Network Mode

All services use `network_mode: host`. This is intentional for Linux VPS:

- 3x-ui can create new inbounds on arbitrary ports without editing Compose.
- MTProxy, Squid, and Dante bind directly to the VPS ports from `.env`.
- Docker Desktop on macOS/Windows is not the target runtime.

Open the same ports in the VPS firewall or cloud security group.

## Auth

Squid and Dante are password-protected only. They are not configured as open
proxies.

Examples after replacing `<server>` and reading passwords from `.env`:

```text
http://proxy:<SQUID_PASSWORD>@<server>:3128
socks5://socks:<DANTE_PASSWORD>@<server>:1080
```

3x-ui stores its own generated/admin state inside the `xui-db` Docker volume.
Open:

```text
http://<server>:2053<XUI_INIT_WEB_BASE_PATH>
```

## Commands

```bash
sudo docker compose ps
sudo docker compose logs -f
sudo docker compose logs -f squid
sudo docker compose logs -f dante
sudo docker compose logs -f mtproxy
sudo docker compose logs -f 3x-ui
```

Restart after config changes:

```bash
sudo ./install.sh
```

Stop everything:

```bash
sudo docker compose down
```

## Host Mode

The old direct-to-system installer is still available for comparison:

```bash
sudo ./install.sh host
```

For your intended setup, use Docker mode.
