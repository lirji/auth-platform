#!/bin/bash
# 仅为隔离验证构建，保留上游前端、入口、运行用户与基础镜像。不发布镜像。
set -euo pipefail
umask 077
cd "$(dirname "$0")"
base=casbin/casdoor@sha256:138b5e46d49ad678ea2d53487fa74f8aae6e3ee3a670fc1b62ebe981c2a9d964
archive=4fbb291793d524fb306c1ba7a95937370411787a5e5b76be30108427775834e7
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
docker image inspect "$base" >/dev/null 2>&1 || docker pull "$base" >&2
arch=$(docker image inspect --format '{{.Architecture}}' "$base")
case "$arch" in arm64|amd64) ;; *) exit 1 ;; esac
curl -fsSL --retry 3 https://codeload.github.com/casdoor/casdoor/tar.gz/refs/tags/v4.11.0 -o "$work/source.tgz"
echo "$archive  $work/source.tgz" | shasum -a 256 -c - >&2
tar xzf "$work/source.tgz" -C "$work"
patchfile="$PWD/redirect-uri.patch"
revision=nexus-u1-$(shasum -a 256 "$patchfile" | cut -d' ' -f1)
mkdir "$work/image"
(
  cd "$work/casdoor-4.11.0"
  patch -s -p1 < "$patchfile"
  # 基线版本保持不变，另以 commitId 显式标记本地补丁，启动时必须再次核对。
  CGO_ENABLED=0 GOOS=linux GOARCH="$arch" GOMAXPROCS=5 go build -mod=readonly -trimpath -buildvcs=false \
    -ldflags="-s -w -X github.com/casdoor/casdoor/util.Version=v4.11.0 -X github.com/casdoor/casdoor/util.CommitId=$revision" \
    -o "$work/image/server" .
  chmod 755 "$work/image/server"
)
printf 'FROM %s\nCOPY server /server\nLABEL ai.nexus.casdoor.revision="%s"\n' "$base" "$revision" > "$work/image/Dockerfile"
docker build --provenance=false --network=none --iidfile "$work/id" "$work/image" >&2
cat "$work/id"
