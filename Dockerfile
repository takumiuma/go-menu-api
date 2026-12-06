# syntax=docker/dockerfile:1
#
# フロントエンド（vue-menu）とAPI（go-menu-api）を1つのイメージにまとめるマルチステージビルド。
# Cloud Run で同一オリジン配信し、IAP で丸ごと保護する構成を想定している。
#
# ビルド例:
#   docker build \
#     --build-arg AUTH0_DOMAIN=xxx.auth0.com \
#     --build-arg AUTH0_CLIENT_ID=xxxx \
#     -t go-menu .

ARG GO_VERSION=1.27
ARG NODE_VERSION=22

# ---- 1. フロントエンドのビルド（Nuxt の静的出力） ----
FROM node:${NODE_VERSION}-bookworm-slim AS frontend
ARG VUE_MENU_REPO=https://github.com/takumiuma/vue-menu.git
ARG VUE_MENU_REF=master
ARG AUTH0_DOMAIN
ARG AUTH0_CLIENT_ID

RUN apt-get update \
  && apt-get install -y --no-install-recommends git ca-certificates \
  && rm -rf /var/lib/apt/lists/*

WORKDIR /app
RUN git clone --depth 1 --branch "${VUE_MENU_REF}" "${VUE_MENU_REPO}" .
RUN corepack enable && yarn install --immutable

# 同一オリジン配信なので API のベース URL は空（相対パス）にする
ENV NITRO_PRESET=static \
    VITE_API_BASE_URL="" \
    AUTH0_DOMAIN=${AUTH0_DOMAIN} \
    AUTH0_CLIENT_ID=${AUTH0_CLIENT_ID}
RUN yarn generate

# ---- 2. API のビルド ----
FROM golang:${GO_VERSION}-alpine AS backend
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/go-menu .

# ---- 3. 実行イメージ ----
FROM gcr.io/distroless/static-debian12:nonroot
WORKDIR /app
COPY --from=backend /out/go-menu /app/go-menu
COPY --from=frontend /app/.output/public /app/public

ENV STATIC_DIR=/app/public \
    GIN_MODE=release
EXPOSE 8080
ENTRYPOINT ["/app/go-menu"]
