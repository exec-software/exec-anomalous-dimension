<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Notices

Anomalous Dimension is copyright (C) 2008 - 2026 Execute Software and is released
under the MIT licence in [`license`](license).

This file is the attribution register for work made by others. Record a
dependency when it is added, not at release time: its name, who made it, and
its licence, with the full licence text bundled under [`licenses/`](licenses).
A shipped about or credits surface renders from this file, so an omission here
is an omission in the product.

## Compression test

The optional [compression test](docs/adr/0088-zpipe.md) reads Mark
Adler's public-domain zpipe 1.4 example and the zlib 1.3.2 sources
from caller-supplied files. The linked programs contain zlib by
Jean-loup Gailly and Mark Adler under the [zlib licence](licenses/Zlib.txt).
The Dimension source distribution includes the test harness and
checksums. It does not include those third-party sources.

## Execute integration sources

The HAG Info check reads [Execute Software's archived C utility](https://github.com/exec-software/exec-hag/tree/93c464c6c6256b142bb0cef3bae3f3eb03b63326/legacy/tools/hag-info)
from a user-supplied checkout. Its source and headers remain in HAG.
The linked application includes HAG code under the same [MIT licence](license).

The HAG test profile includes a patch against
[Anomalous at 21f7364c](https://github.com/exec-software/exec-anomalous/tree/21f7364c37c3aa5a5b96e923077e9cf14d75ec51).
Execute Software distributes that code and the generated test image
under the same [MIT licence](license).

The native NDK example check reads [Execute Software’s C source](https://github.com/exec-software/exec-anomalous-tools-android-ndk/tree/f57f75f6791d4720cee2d525d8a2fd286aa40307)
from the OS submodule under the [MIT licence](license).

The CMake tests also build the [archived HAG allocator](https://github.com/exec-software/exec-hag/tree/93c464c6c6256b142bb0cef3bae3f3eb03b63326/legacy/hag/memory)
under the same licence. The optional [Ny vessel installation](https://github.com/exec-software/exec-anomalous-vessels-ny-vessel/tree/4da68551cbde87b44cc6324ad62cbeb1157cbd07)
keeps Execute Software's MIT licence alongside the assembly and linker script.

## Third-party work

<!-- Entry format:
### Name
- By: author or project
- Licence: SPDX identifier — licenses/<file>
- Used for: what it does here
-->

### LLVM libc++abi 21.1.8

- By: The LLVM Project
- Licence: Apache-2.0 WITH LLVM-exception — [full text](licenses/Apache-2.0-WITH-LLVM-exception.txt)
- Used for: C++ type information, dynamic casts and exception handling in statically linked
  vessels. [The selected files](code/kit/llvm/SHA256SUMS) come unchanged from
  [llvmorg-21.1.8](https://github.com/llvm/llvm-project/tree/llvmorg-21.1.8/libcxxabi).

### LLVM libunwind 21.1.8

- By: The LLVM Project
- Licence: Apache-2.0 WITH LLVM-exception — [full text](licenses/Apache-2.0-WITH-LLVM-exception-libunwind.txt)
- Used for: DWARF stack unwinding for C++ exceptions. [The selected files](code/kit/llvm/SHA256SUMS)
  come unchanged from [llvmorg-21.1.8](https://github.com/llvm/llvm-project/tree/llvmorg-21.1.8/libunwind).

## Required attribution text

Some licences require exact wording. Reproduce it byte-for-byte here and do not
edit, reflow, or summarise it. Mark each block with the work it belongs to.

<!-- Entry format:
### Name — required text, do not edit
> the exact required wording
-->

_None yet._
