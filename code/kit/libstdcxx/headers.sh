# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Sourced by the Dimension driver for explicitly selected GNU headers only.
# Never edit the installed library. Keep all vendor copyright notices in
# the translation unit's private copies and leave unknown layouts alone.
dimension_gnu_headers() {
    local include=$1 config=$2 target=$3
    local release
    release=$(awk '$1 == "#define" && $2 == "_GLIBCXX_RELEASE" {print $3}' "$config/bits/c++config.h")
    case $release in 13|14) ;; *) return 0 ;; esac
    [[ -f $include/bits/stl_algobase.h && -f $include/limits ]] || return 0
    mkdir "$target/bits"
    # The unguarded definition alone requires x87, even for std::array<int>.
    # A deleted overload keeps unsupported calls ill-formed.
    awk '
        BEGIN { print "// Adapted for Anomalous general registers, 2026-12-28"; print "#line 1 \"bits/stl_algobase.h\"" }
        /^  __size_to_integer\(long double __n\) \{ return \(long long\)__n; \}$/ {
            print "  __size_to_integer(long double) = delete;"
            count++
            next
        }
        { print }
        END { if (count != 1) exit 1 }
    ' "$include/bits/stl_algobase.h" > "$target/bits/stl_algobase.h" ||
        fail 'unexpected GNU size conversion definition for this target'
    # Leave the long-double specialization incomplete. Integer limits and
    # checked numeric algorithms continue to come from the user's library.
    awk '
        BEGIN { print "// Adapted for Anomalous general registers, 2026-12-28"; print "#line 1 \"limits\"" }
        /^    struct numeric_limits<long double>$/ {
            print $0 ";"
            count++
            skip = 1
            next
        }
        skip && /^    };$/ { skip = 0; print "#line " (NR + 1); next }
        !skip { print }
        END { if (skip || count != 1) exit 1 }
    ' "$include/limits" > "$target/limits" ||
        fail 'unexpected GNU long-double limits definition for this target'
}
