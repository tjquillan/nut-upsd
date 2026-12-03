# Build Alpine's nut package from apk/, which adds a backport of
# networkupstools/nut@1be2ec44d7 (Tripp Lite realpower fix). Keep this base
# identical to the runtime FROM below.
FROM alpine:3.24 AS nut-apk
# abuild runs as root here, so tar keeps the tarball's file owner and git (used
# by the APKBUILD's prepare) would refuse the source tree without safe.directory.
RUN apk add --no-cache alpine-sdk && \
    abuild-keygen -a -n && cp /root/.abuild/*.rsa.pub /etc/apk/keys/ && \
    git config --global --add safe.directory '*'
COPY apk/ /build/fork/nut/
WORKDIR /build/fork/nut
RUN apk update && abuild -F -r && cp /root/.abuild/*.rsa.pub /root/packages/

FROM alpine:3.24
ARG BUILD_DATE
ARG VCS_REF
LABEL org.opencontainers.image.authors="Rich Braun docker@instantlinux.net" \
    org.opencontainers.image.source=https://github.com/instantlinux/docker-tools \
    org.label-schema.build-date=$BUILD_DATE \
    org.label-schema.license=GPL-2.0 \
    org.label-schema.name=nut-upsd \
    org.label-schema.vcs-ref=$VCS_REF \
    org.label-schema.vcs-url=https://github.com/instantlinux/docker-tools
ARG NUT_VERSION=2.8.5-r101
ARG UID=2039
ENV ACTIONS= \
    API_USER=upsmon \
    API_PASSWORD= \
    DESCRIPTION=UPS \
    DRIVER=usbhid-ups \
    GROUP=nut \
    INSTCMDS= \
    MAXAGE=15 \
    NAME=ups \
    NOTIFYCMD= \
    NUT_DEBUG_LEVEL=0 \
    NUT_QUIET_INIT_SSL=true \
    NUT_QUIET_INIT_UPSNOTIFY=true \
    POLLINTERVAL= \
    POLLONLY= \
    PORT=auto \
    SDORDER= \
    SECRETNAME=nut-upsd-password \
    SERIAL= \
    SERVER=primary \
    ULIMIT=2048 \
    USER=nut \
    VENDORID=
HEALTHCHECK CMD upsc $NAME@localhost:3493 2>&1|grep -q stale && \
    killall -TERM upsmon || true

RUN --mount=type=bind,from=nut-apk,source=/root/packages,target=/tmp/packages \
    echo "@edge https://dl-cdn.alpinelinux.org/alpine/edge/community" \
      >> /etc/apk/repositories && \
    echo "@edgemain https://dl-cdn.alpinelinux.org/alpine/edge/main" \
      >> /etc/apk/repositories && \
    adduser -DH -g nut -h /var/lib/nut -u $UID -s /sbin/nologin nut && \
    addgroup root nut && \
    cp /tmp/packages/*.rsa.pub /etc/apk/keys/ && \
    apk add --no-cache dash && \
    apk add -u --no-cache --repository /tmp/packages/fork nut=$NUT_VERSION \
      busybox curl linux-pam libcrypto3 libexpat libssl3 libusb musl@edgemain \
      net-snmp-libs util-linux musl-utils@edgemain nghttp2-libs && \
    chown -R root:$UID /run /etc/nut && chmod 2770 /run /etc/nut

EXPOSE 3493
COPY entrypoint.sh /usr/local/bin/
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
