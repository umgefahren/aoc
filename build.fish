#!/usr/bin/env fish
# Build a C or Rust solution as a static x86-64 Linux binary with maximum
# optimizations for the benchmark judge's CPU (AMD Ryzen 8845HS = Zen 4).
#
#   ./build.fish solution.c  [output]
#   ./build.fish solution.rs [output]
#
# Without [output] the binary lands next to the source, named after it
# (2026/01/part1.c -> 2026/01/part1).
#
# C is built with gcc + musl in an amd64 Alpine container (needs Docker).
# Rust is cross-compiled locally with rustc for x86_64-unknown-linux-musl.

set -l cpu znver4

if test (count $argv) -lt 1 -o (count $argv) -gt 2
    echo "usage: build.fish <file.c|file.rs> [output]" >&2
    exit 1
end
if not test -f "$argv[1]"
    echo "build.fish: no such file: $argv[1]" >&2
    exit 1
end

set -l src (path resolve $argv[1])
set -l out (path change-extension '' $src)
if test (count $argv) -eq 2
    set out (path resolve $argv[2])
end

switch (path extension $src)
    case .c
        set -l cflags -O3 -march=$cpu -mtune=$cpu -flto \
            -static -no-pie -fno-pie \
            -fomit-frame-pointer -fno-stack-protector -fno-asynchronous-unwind-tables \
            -ffunction-sections -fdata-sections -Wl,--gc-sections -Wl,-O1 -s -Wall

        docker run --rm --platform linux/amd64 \
            -v (path dirname $src):/src:ro -v (path dirname $out):/out -w /src \
            alpine:3.22 sh -c 'apk add --no-cache gcc musl-dev >/dev/null && exec gcc "$@"' gcc \
            $cflags -o /out/(path basename $out) /src/(path basename $src)
        or exit 1

    case .rs
        set -l target x86_64-unknown-linux-musl
        if not contains $target (rustup target list --installed)
            rustup target add $target
            or exit 1
        end

        rustc --edition 2024 --target $target \
            -C opt-level=3 -C target-cpu=$cpu \
            -C lto=fat -C codegen-units=1 \
            -C panic=abort -C relocation-model=static \
            -C strip=symbols -C linker=rust-lld \
            -o $out $src
        or exit 1

    case .asm
        # Flat binary: the source lays out its own ELF header, so no linker
        # and no -march; the instructions are whatever the source says.
        docker run --rm --platform linux/amd64 \
            -v (path dirname $src):/src:ro -v (path dirname $out):/out -w /src \
            alpine:3.22 sh -c 'apk add --no-cache nasm >/dev/null && exec nasm "$@"' nasm \
            -f bin -o /out/(path basename $out) /src/(path basename $src)
        or exit 1
        chmod +x $out

    case '*'
        echo "build.fish: expected a .c, .rs or .asm file, got: $argv[1]" >&2
        exit 1
end

if not test -f $out
    # Happens when Docker can't share the output directory with the host.
    echo "build.fish: compiler succeeded but $out was not written" >&2
    exit 1
end
echo "built $out"
