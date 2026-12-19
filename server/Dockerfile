FROM golang:1.22-alpine AS build

WORKDIR /src
ENV GOPROXY=https://goproxy.cn,direct \
    CGO_ENABLED=0 \
    GOOS=linux

COPY go.mod go.sum ./
RUN go mod download

COPY *.go ./
RUN go build -trimpath -ldflags "-s -w" -o /out/server .

FROM alpine:3.19
RUN apk add --no-cache ca-certificates tzdata curl && \
    adduser -D -H -u 10001 app
WORKDIR /app
COPY --from=build /out/server /app/server
RUN mkdir -p /data/uploads && chown -R app:app /data
USER app
EXPOSE 18081
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s \
  CMD curl -fsS http://127.0.0.1:18081/healthz || exit 1
ENTRYPOINT ["/app/server"]