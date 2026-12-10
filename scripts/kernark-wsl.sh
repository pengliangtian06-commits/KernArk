#!/usr/bin/env bash
# Local installer for a fresh, dedicated KernArk-Ubuntu WSL distribution.
set -euo pipefail

if [[ $EUID != 0 || ${WSL_DISTRO_NAME:-} != KernArk-Ubuntu ]]; then
    echo 'Run as root in the dedicated KernArk-Ubuntu WSL distribution.' >&2
    exit 1
fi

mode=${1:-}
case "$mode" in
    prepare|install|update) ;;
    *) echo 'Usage: kernark-wsl.sh prepare | install UPSTREAM_ARCHIVE | update' >&2; exit 2 ;;
esac
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
namespace=kernark
panel_port=18081

if [[ "$mode" == prepare ]]; then
    if [[ -e /opt/1panel || -e /run/docker.sock ]]; then
        echo 'A panel or Docker daemon already exists in this distribution.' >&2
        exit 1
    fi

    systemctl mask docker.service docker.socket containerd.service
    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    apt-get install -y --no-install-recommends docker.io docker-compose-v2 slirp4netns socat

    install -d -m 0755 /etc/kernark /etc/docker /etc/netns/kernark /usr/local/libexec
    printf 'nameserver 10.0.2.3\n' > /etc/netns/kernark/resolv.conf

    cat > /usr/local/libexec/kernark-forward <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
api=/run/kernark-network/slirp.sock
for ((attempt = 0; attempt < 50; attempt++)); do
    if [[ -S $api ]]; then
        break
    fi
    sleep 0.1
done
request='{"execute":"add_hostfwd","arguments":{"proto":"tcp","host_addr":"127.0.0.1","host_port":18081,"guest_addr":"10.0.2.100","guest_port":18081}}'
response=$(printf '%s\n' "$request" | socat -T 3 - UNIX-CONNECT:"$api")
grep -q '"return"' <<<"$response"
EOF
    chmod 0755 /usr/local/libexec/kernark-forward

    cat > /etc/systemd/system/kernark-network.service <<'EOF'
[Unit]
Description=KernArk isolated WSL network
After=network-online.target
Wants=network-online.target
Before=containerd.service docker.service 1panel-core.service 1panel-agent.service

[Service]
RuntimeDirectory=kernark-network
RuntimeDirectoryMode=0700
ExecStartPre=/usr/sbin/ip netns add kernark
ExecStartPre=/usr/sbin/ip -n kernark link set lo up
ExecStart=/usr/bin/slirp4netns --configure --mtu=1500 --netns-type=path --api-socket=/run/kernark-network/slirp.sock /run/netns/kernark tap0
ExecStartPost=/usr/local/libexec/kernark-forward
ExecStopPost=-/usr/sbin/ip netns delete kernark

[Install]
WantedBy=multi-user.target
EOF

    for service in containerd docker 1panel-core 1panel-agent; do
        dropin=/etc/systemd/system/$service.service.d
        install -d "$dropin"
        cat > "$dropin/kernark-network.conf" <<'EOF'
[Unit]
BindsTo=kernark-network.service
After=kernark-network.service

[Service]
EOF
        case "$service" in
            docker)
                cat >> "$dropin/kernark-network.conf" <<'EOF'
ExecStart=
ExecStart=/usr/bin/nsenter --net=/run/netns/kernark -- /usr/bin/dockerd -H fd:// --containerd=/run/containerd/containerd.sock
EOF
                ;;
            containerd)
                cat >> "$dropin/kernark-network.conf" <<'EOF'
ExecStart=
ExecStart=/usr/bin/nsenter --net=/run/netns/kernark -- /usr/bin/containerd
EOF
                ;;
            1panel-*)
                cat >> "$dropin/kernark-network.conf" <<'EOF'
NetworkNamespacePath=/run/netns/kernark
BindReadOnlyPaths=/etc/netns/kernark/resolv.conf:/etc/resolv.conf
EOF
                ;;
        esac
    done

    if curl --silent --show-error --output /dev/null --max-time 8 \
        --proxy http://127.0.0.1:7897 https://registry-1.docker.io/v2/; then
        cat > /etc/docker/daemon.json <<'EOF'
{
  "dns": ["10.0.2.3"],
  "proxies": {
    "http-proxy": "http://10.0.2.2:7897",
    "https-proxy": "http://10.0.2.2:7897",
    "no-proxy": "localhost,127.0.0.1,10.0.2.3,10.0.2.100"
  }
}
EOF
        for service in 1panel-core 1panel-agent; do
            cat > "/etc/systemd/system/$service.service.d/kernark-proxy.conf" <<'EOF'
[Service]
Environment=HTTP_PROXY=http://10.0.2.2:7897
Environment=HTTPS_PROXY=http://10.0.2.2:7897
Environment=NO_PROXY=localhost,127.0.0.1,10.0.2.3,10.0.2.100
EOF
        done
    fi

    systemctl unmask docker.service docker.socket containerd.service
    systemctl daemon-reload
    systemctl enable --now kernark-network.service
    systemctl enable --now containerd.service docker.service
    docker info --format 'Docker {{.ServerVersion}}, root {{.DockerRootDir}}'
    exit
fi

systemctl is-active --quiet docker.service
systemctl is-active --quiet kernark-network.service
for component in core agent; do
    test -x "$repo/build/1panel-$component"
done

if [[ "$mode" == update ]]; then
    backup=$(mktemp -d /var/tmp/kernark-binaries.XXXXXX)
    for directory in /usr/bin /usr/local/bin; do
        install -d "$backup$directory"
        cp -p "$directory"/1panel-{core,agent} "$backup$directory/"
    done
    systemctl stop 1panel-agent.service 1panel-core.service
    if ! install -m 0755 "$repo/build/1panel-core" "$repo/build/1panel-agent" /usr/bin/ ||
        ! install -m 0755 "$repo/build/1panel-core" "$repo/build/1panel-agent" /usr/local/bin/ ||
        ! systemctl start 1panel-core.service 1panel-agent.service; then
        for directory in /usr/bin /usr/local/bin; do
            cp -p "$backup$directory"/1panel-{core,agent} "$directory/"
        done
        systemctl start 1panel-core.service 1panel-agent.service
        exit 1
    fi
    printf 'Previous binaries saved in %s\n' "$backup"
    exit
fi

if [[ $# != 2 || ! -r $2 || -e /opt/1panel ]]; then
    echo 'Supply the official v2.6.0 Linux amd64 archive and use a fresh panel installation.' >&2
    exit 2
fi

umask 077
stage=$(mktemp -d /var/tmp/kernark-install.XXXXXX)
archive=$(realpath "$2")
printf '%s  %s\n' 9f1340a9aaa54636fad31215922dec6c751bcd6f5b5b4fdf0a89899e419030c2 "$archive" | sha256sum -c -
tar -xzf "$archive" -C "$stage"
cd "$stage/1panel-v2.6.0-linux-amd64"
for component in core agent; do
    install -m 0755 "$repo/build/1panel-$component" "./1panel-$component"
done

printf 'cn\n' > .selected_edition
export PANEL_NON_INTERACTIVE=true PANEL_LANG=zh PANEL_INSTALL_DIR=/opt
export PANEL_PORT=$panel_port PANEL_USERNAME=kernarkadmin
export PANEL_ENTRANCE="kernark_$(openssl rand -hex 6)"
export PANEL_PASSWORD="Ka_$(openssl rand -hex 11)"
export PANEL_INSTALL_DOCKER=n PANEL_CONFIGURE_ACCELERATOR=n PANEL_REPLACE_DAEMON_JSON=n
printf 'URL=http://127.0.0.1:%s/%s\nUSERNAME=%s\nPASSWORD=%s\n' \
    "$PANEL_PORT" "$PANEL_ENTRANCE" "$PANEL_USERNAME" "$PANEL_PASSWORD" > /etc/kernark/initial-login
private_log=/var/log/kernark-install.log
if ! ip netns exec "$namespace" bash install.sh >"$private_log" 2>&1; then
    echo "Installer failed. See $private_log locally." >&2
    exit 1
fi
for service in 1panel-core.service 1panel-agent.service docker.service; do
    systemctl is-active "$service"
done
printf 'http://127.0.0.1:%s/%s\n' "$PANEL_PORT" "$PANEL_ENTRANCE"
