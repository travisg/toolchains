# AGENTS.md

Bash scripts that download, patch and build bare-metal GCC cross toolchains
(binutils + gcc + libgcc + gdb, C/C++ only, no libc or libstdc++) for a list of
architectures. `doit` does all the work; everything else supports it.

## Commands

Run the scripts from the repo root: most of them use paths relative to the current
directory. `env.bash` can be sourced from anywhere.

- `./doit -f -a "i386 aarch64"`: fetch sources and build toolchains for the
  listed architectures into the current directory. `-h` lists the options.
- `./doit -f -c -q -o build -a riscv64`: one architecture, with ccache, output
  to `build/`, and logging only to `build/build.log`. Add `-g` to skip gdb.
- `./fullbuild`: the full set of regularly kept architectures, stripped, in
  `build/`. Needs ccache. Edit its `ARCHES` lines to change the set. Extra
  arguments go to `doit`.
- `./containerbuild [doit options]`: the same build inside a Debian 12 container
  (`Containerfile`, podman or docker), with output in `build/container/`. Use it for
  toolchains that other machines will run. With no arguments it runs `fullbuild`.
  Set `OUTDIR` to change the output directory; `-o` has no effect.
- `./cleanit [-o <dir>]`: clean one output directory, by default the current one. It
  removes the build dirs, the extracted sources of the versions currently in
  `toolvers`, the log and the extraction stamp, and keeps installed toolchains and
  `archives/`.
- `. ./env.bash`: add the toolchains sitting next to `env.bash` to `PATH`. It
  doesn't look in `build/`, and skips any path containing "build".

`doit` builds architectures one after another. Once the sources are extracted,
several runs for different architectures can share an output directory, which is much
faster for the full set. Give each a smaller `-j`, since the Linux default is twice
the CPU count. They all append to the same `build.log`.

Host requirements: a C/C++ compiler, `makeinfo` (texinfo), `wget` or `wget2`, and
`shasum`. `updatetoolvers` needs `wget` and `gpg`. Linux, macOS and FreeBSD
hosts are supported, so avoid GNU-only tool flags.

## Testing changes

There is no test suite or CI.

- Lint with `shellcheck -S warning`. The older scripts have existing findings, so
  look for new ones.
- To test extraction and patching in seconds, link or copy `archives/` into an empty
  directory and run `./doit -q -o <dir> -a none`. It extracts and patches everything,
  then fails at configure because `none` isn't an architecture. Success is a
  `.extracted-stamp` in the directory.
- Otherwise build an affected architecture, which takes several minutes. For the
  patches, check that `x86_64-elf-gcc --print-multi-lib` lists `no-red-zone`, that
  `riscv64-elf-gcc --print-multi-lib` lists the `medany` variants, and that
  `riscv64-elf-ld` accepts `-shared` and `-pie`.

`multilib-test` prints which libgcc variant is picked for a range of riscv64 and
arm flags. The toolchain paths in it are hardcoded to an old gcc version, so
update the `GCC=` lines before running it.

## Portability of the built toolchains

A toolchain only runs on hosts with at least the glibc it was built against, and
gdb links to the build host's exact libpython if its headers are installed. Only
count on a plain `doit` build running on the same distro release. `containerbuild`
targets glibc 2.36 and leaves Python out of gdb. `pkg-config` and the `-dev`
packages in `Containerfile` matter: configure silently drops zstd, expat or curses
support when it can't find them.

## Updating versions

1. Run `./cleanit` before editing, while `toolvers` still names the old source
   directories. Do it for each output directory in use, e.g. `-o build` and
   `-o build/container`.
2. Edit the `*VER` lines in `toolvers`.
3. Run `./updatetoolvers`. It downloads the tarballs and signatures into
   `./archives`, verifies them against `gnu-keyring.gpg` (untracked; fetch it from
   https://ftp.gnu.org/gnu/gnu-keyring.gpg), and rewrites `toolvers` with new
   SHA-256 hashes. Never edit the hashes by hand. The script regenerates the
   whole file, so comments added to `toolvers` are lost.
4. Check that `patches/` still applies, then build the architectures the patches
   affect: `x86_64`, `riscv32` and `riscv64`.

Signatures are only checked here; `doit` checks the SHA-256 hashes alone.

All six packages are fetched as `.tar.xz`; a release only published in another
format needs changes in both `doit` and `updatetoolvers`. Those two and `cleanit`
each list the packages by hand, so adding one means editing all three.

## How doit works

Everything lives under the output directory (`-o`, default the current
directory): `archives/`, extracted sources, `build-<tool>-<ver>-<arch>-<os>-<hostarch>/`
and the installed `<target>-<gccver>-<os>-<hostarch>/`. `doit -o build` uses
`build/archives`, separate from the `./archives` that `updatetoolvers` fills.

gmp, mpc and mpfr are not built separately. They are symlinked into the gcc source
tree (gmp and mpfr into gdb's too) and built in-tree.

Stamp files make reruns incremental, and they don't track their inputs:

- `.extracted-stamp` covers extraction of all the sources and has no version in
  it. After changing `toolvers` or `patches/`, run `cleanit`, or the new sources
  are never extracted.
- `built.txt` in each build dir skips that tool. Build dirs are named by
  architecture, not target triple or flags, so changing `-T`, `-B`, `-G`, `-D` or
  the configure options in `doit` needs the matching `build-*` dirs deleted.

Per-architecture behaviour is in three `case` statements in the main loop:

- Target triple, keyed on arch: `<arch>-elf` unless listed (`arm` is `arm-eabi`,
  `alpha`, `vax` and `pdp11` have their own). `-T` overrides it. `vax` and `alpha`
  target NetBSD and don't really build without its sysroot.
- gcc configure options, keyed on the resulting triple.
- gdb configure options, also keyed on the triple. gdb doesn't support every
  architecture; use `-g` for those. For `pdp11` its configure skips gdb by itself.

Patches are `patches/<tool>-patch-NNN`, applied in sorted order with `-p1` for
binutils and gcc:

- `binutils-patch-000`: shared library and PIE linker scripts for riscv-elf.
  Without them `ld` rejects `-shared` and `-pie`.
- `gcc-patch-000`: a no-red-zone libgcc for x86_64-elf. LK builds x86-64 with
  `-mno-red-zone` and links this one.
- `gcc-patch-001`: `medany` libgcc variants for `rv64imac` and `rv64imafdc`, used by
  LK's 64-bit riscv builds.

Keep the resulting libgcc directory names stable. Builds are published at
https://newos.org/toolchains, and lkuser refers to `rv64imafdc/lp64d/medany` and
`thumb/v7-a+simd/hard` by path. When a version bump breaks a patch, regenerate it
instead of switching to options like `--with-multilib-generator`, which rename them.

Patches are applied with `patch -F0`, so a hunk whose context has drifted fails the
build; regenerate the patch against the new version. gdb is wired for patches but
has none. gmp, mpc and mpfr aren't: a patch for one of those is ignored unless its
`extract-tool` call in `doit` passes a prefix.

Errors are caught by an `ERR` trap, which functions don't inherit. Inside a
function, add an explicit `|| exit 1`. Wrap build commands in `log` so that their
output reaches `build.log` and `-q` works.

## Commit messages

Prefix the subject with the script or area in brackets, e.g.
`[doit] fall back to wget2` or `[toolvers] gcc 16.1.0, binutils 2.46.1`.
