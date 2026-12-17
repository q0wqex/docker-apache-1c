ARG ONEC_DIST_FILE=dist/.gitkeep
ARG ONEC_DIST_URL=""

FROM debian:bookworm-slim AS builder

ARG ONEC_DIST_FILE
ARG ONEC_DIST_URL

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        tar \
        gzip \
        bzip2 \
        unzip \
        dpkg \
    && rm -rf /var/lib/apt/lists/*

COPY scripts/install-1c.sh /tmp/install-1c.sh
COPY ${ONEC_DIST_FILE} /tmp/dist/

RUN sed -i 's/\r$//' /tmp/install-1c.sh \
    && chmod +x /tmp/install-1c.sh \
    && /tmp/install-1c.sh

FROM httpd:2.4

LABEL org.opencontainers.image.title="docker-apache-1c" \
      org.opencontainers.image.description="Minimal Apache 2.4 image with 1C:Enterprise web server extension (wsap24.so)"

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        locales \
        tzdata \
        libglib2.0-0 \
        libxml2 \
    && sed -i 's/^# *ru_RU.UTF-8 UTF-8/ru_RU.UTF-8 UTF-8/' /etc/locale.gen \
    && locale-gen \
    && rm -rf /var/lib/apt/lists/*

ENV LANG=ru_RU.UTF-8 \
    LC_ALL=ru_RU.UTF-8 \
    TZ=Europe/Moscow

COPY --from=builder /opt/1c-runtime/ /opt/

RUN mkdir -p /usr/local/apache2/conf/1c /usr/local/apache2/conf/1c-publications /publications \
    && echo "OK" > /usr/local/apache2/htdocs/healthz \
    && printf '\nIncludeOptional conf/1c/*.conf\nIncludeOptional conf/1c-publications/*.conf\n' >> /usr/local/apache2/conf/httpd.conf

COPY config/1c-base.conf /usr/local/apache2/conf/1c/00-1c-base.conf
COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh

RUN sed -i 's/\r$//' /usr/local/bin/entrypoint.sh /usr/local/apache2/conf/1c/00-1c-base.conf \
    && chmod +x /usr/local/bin/entrypoint.sh

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD curl -fsS http://127.0.0.1/healthz >/dev/null || exit 1

EXPOSE 80

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
