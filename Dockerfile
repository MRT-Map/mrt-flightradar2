FROM rustlang/rust:nightly-slim@sha256:2bb7de1d45e3ace30159ed403b5c23431e967802fad01393b7361c3a390c8af0 AS chef
WORKDIR /app
SHELL ["/bin/bash", "-euo", "pipefail", "-c"]
# renovate: datasource=deb depName=curl extractVersion=^(?<version>[^+]+)
ENV CURL_VERSION="8.14.1-2"
# renovate: datasource=deb depName=pkg-config
ENV PKG_CONFIG_VERSION="1.8.1-4"
# renovate: datasource=deb depName=libssl-dev extractVersion=^(?<version>[^~]+)
ENV LIBSSL_VERSION="3.5.10-1"
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl="${CURL_VERSION}+*" \
    pkg-config="${PKG_CONFIG_VERSION}" \
    libssl-dev="${LIBSSL_VERSION}~*" \
    && rm -r /var/lib/apt/lists/* && apt-get clean
RUN curl -L --proto '=https' --tlsv1.2 -sSf https://raw.githubusercontent.com/cargo-bins/cargo-binstall/main/install-from-binstall-release.sh | bash
RUN cargo binstall cargo-chef


FROM chef AS planner
COPY . .
RUN cargo chef prepare --recipe-path recipe.json

FROM chef AS builder
RUN mkdir ~/.cargo && \
    printf '[target.x86_64-unknown-linux-gnu]\nlinker = "clang"\nrustflags = ["-Zshare-generics=y", "-Zthreads=8"]' > ~/.cargo/Config.toml

COPY --from=planner /app/recipe.json recipe.json

FROM builder AS check
RUN cargo chef cook --release --check --recipe-path recipe.json
COPY . .
RUN cargo +nightly check --release

FROM builder AS build
RUN cargo chef cook --release --recipe-path recipe.json
COPY . .
RUN cargo +nightly build --release


FROM node:trixie-slim@sha256:733cc443cf6497f7bbaa3e522c0367f36a806b53713eae68cbc28bfbc5e8849b AS runtime
WORKDIR /app
SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

# renovate: datasource=deb depName=curl extractVersion=^(?<version>[^+]+)
ENV CURL_VERSION="8.14.1-2"
# renovate: datasource=deb depName=libcurl4t64 extractVersion=^(?<version>[^+]+)
ENV LIBCURL_VERSION="8.14.1-2"

RUN apt-get update && apt-get install -y --no-install-recommends \
    curl="${CURL_VERSION}+*" \
    libcurl4t64="${LIBCURL_VERSION}+*" \
    && rm -r /var/lib/apt/lists/* && apt-get clean

COPY --from=build /app/target/release/mrt-flightradar2 .
RUN mkdir ats

EXPOSE 3000
CMD ["./mrt-flightradar2"]
