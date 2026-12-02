FROM debian:12-slim

ARG NODE_MAJOR=20

LABEL org.opencontainers.image.title="Xenntzy Website Runtime" \
      org.opencontainers.image.description="All-in-One Pterodactyl Website Runtime (Nginx + PHP 8.2 + Multi-Version Node.js + Silent Cloudflare Tunnel)" \
      org.opencontainers.image.authors="xenn@admin.com"

ENV DEBIAN_FRONTEND=noninteractive \
    USER=container \
    HOME=/home/container \
    NGINX_ENABLED=true \
    PHP_ENABLED=true \
    WEBROOT=/home/container/www \
    NODE_START_CMD="" \
    CLOUDFLARE_TUNNEL_ENABLED=true

RUN apt-get update && apt-get install -y --no-install-recommends \
    bash ca-certificates curl gnupg nginx php8.2-fpm php8.2-cli \
    php8.2-common php8.2-curl php8.2-mbstring php8.2-xml \
    php8.2-zip php8.2-gd php8.2-mysql php8.2-pgsql \
    git unzip zip \
    && mkdir -p /etc/apt/keyrings \
    && curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
       | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg \
    && echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_${NODE_MAJOR}.x nodistro main" \
       > /etc/apt/sources.list.d/nodesource.list \
    && apt-get update && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 \
       -o /usr/local/bin/cloudflared \
    && chmod +x /usr/local/bin/cloudflared \
    && mkdir -p /home/container/www /tmp/nginx-client /tmp/nginx-proxy /tmp/nginx-fastcgi /tmp/nginx-uwsgi /tmp/nginx-scgi \
    && chmod -R 777 /tmp/nginx-* /var/lib/php/sessions

COPY start.sh /start.sh
RUN chmod +x /start.sh

WORKDIR /home/container
CMD ["/start.sh"]
