# GCC toolchain generator script
Shell script to build plain elf gcc toolchains for various architectures

### Sample run:
`./doit -f -a "i386 x86_64 aarch64"`

This will download the sources and build 3 toolchains, for i386, x86_64 and aarch64. The resulting output will be located in

`<arch>-elf-<gcc version>-<hostos>-<host arch>/`

For example: `aarch64-elf-16.2.0-Linux-x86_64/`

The GCC, binutils and gdb versions are set in `toolvers`. A few arches use a different triple, e.g. `arm` builds `arm-eabi`.

To build toolchains that also run on older Linux distros, use `./containerbuild` (needs podman or docker). It takes the same options as `doit`, except `-o`, and builds in a Debian 12 container. The output goes to `build/container/`.

Run ./doit with -h for help.
