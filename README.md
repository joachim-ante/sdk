# sdk: Apple's build tools, in parts

Apple ships its command line tools (the compiler, git, the macOS SDK) and its Metal toolchain as
two archives of 1.26 GB together, which unpack to 5.5 GB and cannot be downloaded in part. A
build of C++ and Metal shaders on an Apple silicon Mac uses a tenth of that.

This repository has the scripts that download Apple's archives, unpack them and split them into
parts, and it has the parts, as assets of its releases. A program that needs the compiler
downloads the compiler (`c`, of the renderer: `tools/c/install.cpp` there names the four parts
it uses, 111 MB, a gigabyte unpacked).

**The parts are Apple's SDKs and tools, unmodified.** Every file in a part is the file Apple
ships, byte for byte, with its signature: nothing is patched, rebuilt or re-signed. The only
change is which files go together. They are split into parts, and the universal binaries of
the Metal toolchain are thinned to one architecture (`ditto --arch`, which keeps that slice and
its signature as they are). The files are Apple's, under Apple's licence, which does not allow
passing them on; that is known, and the parts are here anyway. The repository is public: a
part is downloaded by its address with no token.

## The parts

Every part is `PART-VERSION.tar.xz`, and unpacks to the paths the files have in Apple's own
install: parts of one source unpacked over each other are that much of the install. The rules
that say which file is in which part are `parts/SOURCE.txt`.

Release `command-line-tools-27.2` (as Apple ships them: arm64 only):

| Part | What it is |
|---|---|
| `compiler-arm64` | clang, ld, ar, libtool, nm, otool, strip, lipo, install_name_tool; clang's own headers and its macOS runtime; the libraries ld is linked against |
| `git-arm64` | git |
| `sdk-macos` | the macOS SDK: headers and `.tbd` stubs of the public and the private frameworks |
| `sdk-macos-swift` | the SDK's Swift modules |
| `sdk-macos-man` | the SDK's man pages |
| `sdk-macos-scripting` | the SDK's Perl, Ruby and Tcl |
| `tools-arm64` | every other tool: dsymutil, objdump, dwarfdump, tapi, make, m4, bison, flex, ... |
| `tools-man` | the tools' man pages |
| `sanitizers-macos` | clang's sanitizer and profile runtimes for macOS |
| `runtimes-ios`, `-tvos`, `-watchos`, `-xros`, `-other` | clang's runtimes for the other platforms |
| `clang-tools-arm64` | clangd, libclang, clang-format |
| `swift-arm64` | the Swift compiler, its package manager, SourceKit, the testing frameworks |
| `lldb-arm64` | the debugger, and the Python it is scripted with |

Release `metal-toolchain-27B47` (universal as Apple ships it: every part is there for `arm64` and
for `x86_64`, its files thinned to the one):

| Part | What it is |
|---|---|
| `metal-compiler-ARCH` | `metal`, `metallib` and the headers of the shading language: `.metal` to `.air` to `.metallib`. A compile loads nothing else. |
| `metal-tools-ARCH` | every other tool: air-opt, air-objdump, air-nm, air-ar, the `-nt` drivers, ... |
| `metal-gpu-apple-ARCH` | the backends for Apple's GPUs: AIR to machine code, for binaries compiled ahead |
| `metal-gpu-amd-intel-ARCH` | the same for AMD's and Intel's |
| `metal-coreai-ARCH` | the compiler of ML models (`coreai-build`) |

## Making them

On a Mac, with nothing installed but what macOS has (and `gh`, signed in, to publish):

```sh
./make.sh sources/command-line-tools.sh      # downloads, unpacks, splits: out/command-line-tools-27.2/
./make.sh sources/metal-toolchain.sh
./publish.sh sources/command-line-tools.sh   # the release and its assets; prints each part's address and SHA-256
./publish.sh sources/metal-toolchain.sh
```

- `make.sh` checks each of Apple's archives against the SHA-256 its source names, and keeps it
  (`work/downloads`) and what it unpacks to (`work/SOURCE-VERSION/tree`): a run after a change
  to the rules splits again without downloading. `work/` and `out/` are not committed.
- Every file of a source is in exactly one part, the first whose rule matches it. A file no
  rule matches stops `make.sh`, and so does a rule that matches nothing.
- A part is the same archive on every run, so its SHA-256 is too: the files in the order of
  their names, one time and one owner for all of them, no extended attributes.
- `publish.sh` never replaces an asset. Whoever names one by its address has the SHA-256 it had.

## A new version of Apple's

1. In the source (`sources/NAME.sh`): the new `VERSION`, the URLs and their SHA-256 (the file's
   comment says where Apple lists them; `shasum -a 256` of a download is its hash), for the
   Metal toolchain its `KEY` too.
2. `./make.sh sources/NAME.sh`. Where it stops over a file no rule matches or a rule that
   matches nothing, the rules (`parts/NAME.txt`) are brought up to what Apple ships now.
3. Try the parts before they are published: unpack those a build uses into an empty directory
   and build with them.
4. `./publish.sh sources/NAME.sh`, and the addresses and hashes it prints go where the parts
   are downloaded (the table `TOOLS` of the renderer's `tools/c/install.cpp`).

The same version split another way (a rule changed, a part added) is `REVISION=2` in the source:
a release of its own, `NAME-VERSION-r2`, beside the first, which stays as it is.
