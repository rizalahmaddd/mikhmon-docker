FROM php:8.2-apache

# Extensions needed by Mikhmon variants (sockets for RouterOS API, gd for voucher logo/QR)
RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    libpng-dev \
    libjpeg-dev \
    libfreetype6-dev \
    unzip \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j$(nproc) sockets gd \
    && a2enmod rewrite headers \
    && rm -rf /var/lib/apt/lists/*

# Lightweight PHP settings tailored for 256MB tenant containers and PHP 8.2 compatibility
RUN { \
    echo 'memory_limit = 96M'; \
    echo 'upload_max_filesize = 4M'; \
    echo 'post_max_size = 6M'; \
    echo 'expose_php = Off'; \
    echo 'display_errors = Off'; \
    echo 'log_errors = On'; \
    echo 'error_reporting = E_ALL & ~E_DEPRECATED & ~E_NOTICE & ~E_WARNING'; \
    echo 'session.cookie_httponly = 1'; \
    echo 'session.use_strict_mode = 1'; \
    echo 'date.timezone = Asia/Jakarta'; \
} > /usr/local/etc/php/conf.d/mikhmon.ini

ARG MIKHMON_REPO=""
ARG MIKHMON_REF="master"
RUN if [ -n "$MIKHMON_REPO" ]; then \
        git clone --depth 1 --branch "$MIKHMON_REF" "$MIKHMON_REPO" /opt/mikhmon-src \
        && rm -rf /opt/mikhmon-src/.git; \
    else \
        mkdir -p /opt/mikhmon-src; \
    fi

VOLUME ["/data"]
EXPOSE 80

COPY entrypoint.sh /usr/local/bin/mikhmon-entrypoint
RUN chmod +x /usr/local/bin/mikhmon-entrypoint

ENTRYPOINT ["mikhmon-entrypoint"]
CMD ["apache2-foreground"]
