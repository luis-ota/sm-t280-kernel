# Same compiler that built the running kernel: "gcc version 14.2.0 (Alpine 14.2.0)".
# pmaports v24.12 builds this kernel with pmb:cross-native, i.e. postmarketOS' gcc-armv7
# cross package (14.2.0) on an Alpine 3.21 x86_64 host. The pmOS repository is signature-verified
# with build.postmarketos.org.rsa.pub copied from the local pmbootstrap checkout.
FROM alpine:3.21
COPY build.postmarketos.org.rsa.pub /etc/apk/keys/build.postmarketos.org.rsa.pub
RUN echo "https://mirror.postmarketos.org/postmarketos/v24.12" >> /etc/apk/repositories \
    && apk add --no-cache \
        gcc-armv7 binutils-armv7 \
        gcc musl-dev make bc flex bison perl openssl-dev linux-headers \
        bash findutils patch dtc dtc-dev kmod coreutils diffutils xz tar file uv python3
WORKDIR /work
