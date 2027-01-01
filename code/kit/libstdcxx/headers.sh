# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Sourced by the Dimension driver for explicitly selected GNU headers only.
# Never edit the installed library. Keep all vendor copyright notices in
# the translation unit's private copies and leave unknown layouts alone.
dimension_gnu_general_headers() {
    local include=$1 target=$2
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
    # C++20 and later define an x87 constructor even for users of atomic<int>.
    # Keep the vendor's integer operations and reject atomic<long double>.
    if [[ -f $include/atomic ]]; then
        awk '
            BEGIN { print "// Adapted for Anomalous general registers, 2026-12-29"; print "#line 1 \"atomic\"" }
            /^    struct atomic<long double> : __atomic_float<long double>$/ {
                print "    struct atomic<long double>;"
                count++
                skip = 1
                next
            }
            skip && /^    };$/ { skip = 0; print "#line " (NR + 1); next }
            !skip { print }
            END { if (skip || count != 1) exit 1 }
        ' "$include/atomic" > "$target/atomic" ||
            fail 'unexpected GNU long-double atomic definition for this target'
    fi
}

dimension_gnu_headers() {
    local include=$1 config=$2 target=$3 cpu=${4:-general}
    local release
    release=$(awk '$1 == "#define" && $2 == "_GLIBCXX_RELEASE" {print $3}' "$config/bits/c++config.h")
    case $release in 13|14) ;; *) return 0 ;; esac
    [[ -f $include/bits/stl_algobase.h && -f $include/limits ]] || return 0
    mkdir "$target/bits"
    if [[ $cpu == general ]]; then
        dimension_gnu_general_headers "$include" "$target"
    fi
    # The target has new and delete. Enable just the vendor's unique_ptr
    # factories, leaving stream insertion and other hosted facilities off.
    if [[ -f $include/bits/unique_ptr.h ]]; then
        awk -v release="$release" '
            BEGIN { print "// Adapted for Anomalous vessel allocation, 2026-12-28"; print "#line 1 \"bits/unique_ptr.h\"" }
            (release == 13 && $0 == "#if __cplusplus >= 201402L && _GLIBCXX_HOSTED") ||
            (release == 14 && $0 == "#ifdef __glibcxx_make_unique // C++ >= 14 && HOSTED") {
                print "#if __cplusplus >= 201402L"
                if (release == 14) {
                    print "#define __cpp_lib_make_unique 201304L"
                    print "#line " (NR + 1)
                }
                count++
                next
            }
            { print }
            END { if (count != 1) exit 1 }
        ' "$include/bits/unique_ptr.h" > "$target/bits/unique_ptr.h" ||
            fail 'unexpected GNU unique_ptr factory guard for this target'
    fi
    # Keep the vendor's string storage, algorithms and integer formatting.
    # Drop stream operators, C library conversions and floating formatting.
    # Check the boundaries in order so a changed header cannot be truncated.
    if [[ -f $include/bits/basic_string.h && -f $include/bits/basic_string.tcc ]]; then
        awk -v release="$release" '
            BEGIN { print "// Adapted for Anomalous strings, 2026-12-30"; print "#line 1 \"bits/basic_string.h\"" }
            function resume() { print "#line " NR; skip = 0; step++ }
            step == 0 && $0 == "    { __lhs.swap(__rhs); }" { print; skip = 1; step++; next }
            step == 1 && $0 == "_GLIBCXX_END_NAMESPACE_VERSION" { resume() }
            step == 2 && $0 == "#include <ext/string_conversions.h>" { print "#line " (NR + 1); step++; next }
            step == 3 && $0 == "_GLIBCXX_BEGIN_NAMESPACE_CXX11" { print; skip = 1; step++; next }
            step == 4 && /^  \/\/ DR 1261[.] .*to_string \/ to_wstring/ { resume() }
            step == 5 && /^  to_string\(.* __val\)$/ { integers++ }
            step == 5 && ((release == 13 && $0 == "#if _GLIBCXX_USE_C99_STDIO") ||
                          (release == 14 && /^#if __glibcxx_to_string >= 202306L/)) { skip = 1; step++ }
            step == 6 && $0 == "_GLIBCXX_END_NAMESPACE_CXX11" { resume() }
            !skip { print }
            END { if (step != 7 || integers != 6) exit 1 }
        ' "$include/bits/basic_string.h" > "$target/bits/basic_string.h" ||
            fail 'unexpected GNU basic_string declarations for this target'
        # Omit hosted stream definitions and host extern templates.
        # The kit supplies its narrow string inserter in <ostream>.
        awk '
            BEGIN { print "// Adapted for Anomalous strings, 2026-12-30"; print "#line 1 \"bits/basic_string.tcc\"" }
            $0 == "#include <bits/cxxabi_forced.h>" { print "#line " (NR + 1); abi++; next }
            $0 == "#undef _GLIBCXX_STRING_CONSTEXPR" { print; skip = 1; start++; next }
            skip && $0 == "#endif // _GLIBCXX_EXTERN_TEMPLATE" {
                print "#line " (NR + 1); skip = 0; finish++; next
            }
            !skip { print }
            END { if (abi != 1 || start != 1 || finish != 1 || skip) exit 1 }
        ' "$include/bits/basic_string.tcc" > "$target/bits/basic_string.tcc" ||
            fail 'unexpected GNU basic_string definitions for this target'
    fi
}

# Only the system-inclusive dependency mode records the temporary GNU
# headers. Track their original sources in both the rule and -MP entries.
dimension_gnu_dependencies() {
    local overlay=$1 include=$2 depfile='' mode=''
    shift 2
    while (( $# )); do
        case $1 in
            -MD) mode=$1 ;;
            -MF) depfile=$2; shift ;;
        esac
        shift
    done
    [[ -n $mode && -n $depfile ]] || return 0
    python3 -B - "$overlay" "$include" "$depfile" <<'PY'
import os
from pathlib import Path
import sys
import tempfile

def make_path(path):
    # Use Clang's Make escaping, including in paths with spaces.
    return os.fsencode(path).replace(b'$', b'$$').replace(b'#', b'\\#').replace(b' ', b'\\ ')

overlay, include, depfile = map(Path, sys.argv[1:])
original = data = depfile.read_bytes()
for header in ('bits/stl_algobase.h', 'limits', 'atomic', 'bits/unique_ptr.h',
               'bits/basic_string.h', 'bits/basic_string.tcc'):
    data = data.replace(make_path(overlay / header), make_path(include / header))
if data != original:
    temp = tempfile.NamedTemporaryFile(dir=depfile.parent, delete=False)
    try:
        with temp:
            os.fchmod(temp.fileno(), depfile.stat().st_mode & 0o777)
            temp.write(data)
        os.replace(temp.name, depfile)
    finally:
        Path(temp.name).unlink(missing_ok=True)
PY
}
