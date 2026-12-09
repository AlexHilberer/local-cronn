ARG CRONN_VERSION=latest
FROM ghcr.io/umputun/cronn:${CRONN_VERSION}
RUN apk add --no-cache bash docker-cli docker-cli-buildx docker-cli-compose
