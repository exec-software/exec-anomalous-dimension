@schema
@pragma once

# execute.fs — directory operations for the Execute runtime.
#
# The dir.* intrinsics are implemented in the NIL VM (nilcompiler/src/vm.cpp)
# and emitted by the native backend, but no shipped nilstd module declares
# them, so they are unreachable from NIL source. This book is that binding.
#
# It belongs upstream in nil.std.io rather than here. Until it moves, the
# Execute runtime cannot create its own directories without it: setup.sh has
# to make every directory in shell instead.

module nilspanner.fs

import nil.std.core

# One entry from a directory listing, as the runtime builds it.
pub struct dir_entry
    pub name: text
    pub path: text
    pub is_file: bool
    pub is_directory: bool
end struct

# True when path exists and is a directory. A regular file answers false.
@intrinsic("dir.exists")
pub fn dir_exists(path: text) -> bool
end fn

# Create path and every missing parent, as mkdir -p does. Answers false when
# the directory already existed as well as on failure, so check dir_exists
# first when the difference matters.
@intrinsic("dir.create")
pub fn dir_create(path: text) -> bool
end fn

# Remove path and everything beneath it, answering how many entries went.
# This is a recursive delete: it does not ask, and it does not stop at a
# mount or a symlink the caller did not expect.
@intrinsic("dir.delete")
pub fn dir_delete(path: text) -> i64
end fn

# Enumerate one directory, not its descendants. A missing path answers an
# empty list rather than failing, so test dir_exists when absence matters.
@intrinsic("dir.list")
pub fn dir_list(path: text) -> array<dir_entry>
end fn
