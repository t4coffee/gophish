# Minify client side assets (JavaScript)
FROM node:latest AS build-js

RUN npm install gulp gulp-cli -g

WORKDIR /build
COPY . .
RUN npm install --only=dev
RUN gulp


# Build Golang binary
FROM golang:1.25.7-alpine AS build-golang

# Install git for dependency resolution and gcc for CGO (sqlite3)
RUN apk add --no-cache git gcc musl-dev

WORKDIR /go/src/github.com/gophish/gophish
COPY . .
# Use the original goose but disable VCS to avoid git issues
RUN go version
RUN GONOPROXY=bitbucket.org go mod download
RUN CGO_CFLAGS="-D_LARGEFILE64_SOURCE" go build -v -o gophish


# Runtime container
FROM alpine:latest

RUN adduser -D -h /opt/gophish -s /bin/sh app

RUN apk add --no-cache jq libcap ca-certificates

WORKDIR /opt/gophish
COPY --from=build-golang /go/src/github.com/gophish/gophish/gophish ./
COPY --from=build-golang /go/src/github.com/gophish/gophish/docker/run.sh ./docker/run.sh
COPY --from=build-golang /go/src/github.com/gophish/gophish/VERSION ./
RUN echo -n '0.12.1' > VERSION
COPY --from=build-js /build/static/js/dist/ ./static/js/dist/
COPY --from=build-js /build/static/css/dist/ ./static/css/dist/
COPY --from=build-golang /go/src/github.com/gophish/gophish/config.json ./
COPY --from=build-golang /go/src/github.com/gophish/gophish/db ./db
COPY --from=build-golang /go/src/github.com/gophish/gophish/templates ./templates
RUN chmod +x gophish docker/run.sh
RUN chown -R app:app /opt/gophish

RUN setcap 'cap_net_bind_service=+ep' /opt/gophish/gophish || true

USER app
RUN sed -i 's/127.0.0.1/0.0.0.0/g' config.json || true
RUN touch config.json.tmp

EXPOSE 3333 8080 8443 80

CMD ["sh", "docker/run.sh"]
