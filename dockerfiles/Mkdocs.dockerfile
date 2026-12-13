# syntax=docker/dockerfile:1
FROM node:24-bookworm-slim

RUN groupmod --new-name mwen node \
    && usermod --login mwen --home /home/mwen --move-home node

ENV NGINX_ROOT=/srv/html \
    NGINX_PORT=80 \
    PROMPTS_DB=/var/lib/nginx-explorer/prompts.db \
    PYTHONUNBUFFERED=1

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates git nginx python3 ripgrep tini util-linux \
    && rm -rf /var/lib/apt/lists/*

COPY . /opt/dev-setup/nginx
WORKDIR /opt/dev-setup/nginx
RUN ./install.sh --port 80 --no-services \
    && mkdir -p /var/lib/nginx-explorer \
    && ln -sf /dev/stdout /var/log/nginx/access.log \
    && ln -sf /dev/stderr /var/log/nginx/error.log

COPY <<'ENTRYPOINT' /usr/local/bin/nginx-viewer
#!/usr/bin/env bash
set -euo pipefail

if [[ -n "${HTML_ROOT:-}" ]]; then
    if [[ ! -d "$HTML_ROOT" ]]; then
        echo "HTML_ROOT must point to a mounted directory: $HTML_ROOT" >&2
        exit 1
    fi
    if [[ ! -L "$NGINX_ROOT" ]]; then
        rmdir "$NGINX_ROOT"
    fi
    ln -sfnT "$HTML_ROOT" "$NGINX_ROOT"
fi

nginx -t
explorer_command=(python3 /opt/dev-setup/nginx/scripts/explorer-server.py --root "$NGINX_ROOT" --port 7576)
if [[ -n "${VIEWER_UID:-}" || -n "${VIEWER_GID:-}" ]]; then
    : "${VIEWER_UID:?VIEWER_UID is required}" "${VIEWER_GID:?VIEWER_GID is required}"
    : "${MD_REVIEW_DIR:?MD_REVIEW_DIR is required}"
    mkdir -p "$MD_REVIEW_DIR"
    chown -R "$VIEWER_UID:$VIEWER_GID" "$MD_REVIEW_DIR" /var/lib/nginx-explorer
    chmod -R u+rwX "$MD_REVIEW_DIR" /var/lib/nginx-explorer
    explorer_command=(setpriv --reuid "$VIEWER_UID" --regid "$VIEWER_GID" --clear-groups "${explorer_command[@]}")
fi
"${explorer_command[@]}" &
explorer_pid=$!
nginx -g 'daemon off;' &
nginx_pid=$!

cleanup() {
    trap - EXIT INT TERM
    kill -TERM "$nginx_pid" "$explorer_pid" 2>/dev/null || true
    wait "$nginx_pid" "$explorer_pid" 2>/dev/null || true
}

trap cleanup EXIT
trap 'exit 0' INT TERM

set +e
wait -n "$nginx_pid" "$explorer_pid"
exit "$?"
ENTRYPOINT

RUN chmod +x /usr/local/bin/nginx-viewer

EXPOSE 80/tcp
ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["/usr/local/bin/nginx-viewer"]
