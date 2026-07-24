#!/bin/bash
set -euxo pipefail
# GitHub-hosted runners are tight on disk; reclaim as much as possible.
sudo rm -rf /usr/local/lib/android \
            /usr/local/.ghcup \
            /usr/share/dotnet \
            /usr/lib/jvm \
            /usr/lib/google-cloud-sdk \
            /usr/lib/dotnet \
            /usr/share/swift \
            /opt/ghc \
            /opt/hostedtoolcache/CodeQL \
            /opt/hostedtoolcache/go \
            /opt/hostedtoolcache/Ruby \
            /opt/hostedtoolcache/Python || true
docker system prune -af || true
df -h
