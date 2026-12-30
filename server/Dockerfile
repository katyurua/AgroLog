FROM golang:1.22-alpine AS builder
WORKDIR /app
COPY go.mod ./
COPY *.go ./
COPY web/ ./web/
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o agrolog-server .

FROM alpine:3.20
WORKDIR /app
RUN apk add --no-cache ca-certificates tzdata
COPY --from=builder /app/agrolog-server /app/agrolog-server
EXPOSE 8080
VOLUME ["/data"]
ENTRYPOINT ["/app/agrolog-server", "-addr", ":8080", "-data", "/data"]
