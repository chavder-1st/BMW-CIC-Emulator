#!/usr/bin/env bash
# Keep the portable archive on the runner. Assemble the AppImage from a
# fresh build and system packages from the oldest tested AppImage baseline.
set -euo pipefail
files=tools/packaging/linux
jammy=ubuntu:22.04@sha256:f8094bc50f643efc04935a4bc01e4050c7e117cfaefc6653c8215aa876f7762f
noble=ubuntu:24.04@sha256:2cdbdced2e493da98397988c0b9d4da21e8d4e4294a9bda51ee17d2df95e246a
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
image=$work/out/Chavder-CIC-Linux-x86_64.AppImage

# Only send tracked build inputs. Exclude host binaries and local lab files.
mkdir "$work/src"
git ls-files -z CMakeLists.txt src tests tools assets/CIC.png docs SECURITY.md THIRD_PARTY_NOTICES.md |
    tar -cf - --null -T - | tar -xf - -C "$work/src"
docker build --platform linux/amd64 --build-arg OS="$jammy" -f "$files/Dockerfile" \
    --output "type=local,dest=$work/out" "$work/src"

offline() {
    docker run --rm --platform linux/amd64 --network none --read-only --cap-drop ALL \
        --security-opt no-new-privileges --user 65534:65534 \
        --tmpfs /tmp:rw,exec,nosuid,nodev,size=256m --workdir /tmp \
        --mount "type=bind,src=$image,dst=/CIC.AppImage,readonly" \
        -e HOME=/tmp -e CHAVDER_CIC_OFFLINE=1 "$@"
}

for os in "$jammy" "$noble"; do
    # Clean system without desktop libraries, installed fonts or FUSE.
    offline -e SDL_VIDEODRIVER=dummy "$os" sh -ec '
        . /etc/os-release
        echo "$PRETTY_NAME / $(getconf GNU_LIBC_VERSION)"
        test ! -e /dev/fuse
        /CIC.AppImage --self-test
        test -s cic-demo.png'
    window=$(docker build -q --load --platform linux/amd64 --build-arg OS="$os" --target window - < "$files/Dockerfile")
    offline -i -e SDL_VIDEODRIVER=x11 "$window" timeout 45 xvfb-run -a -s '-screen 0 800x600x24' sh -es < "$files/window.sh"
done

mkdir -p dist
install -m 755 "$image" dist/
stat -c '%n %s bytes' "dist/${image##*/}"
sha256sum "dist/${image##*/}"
