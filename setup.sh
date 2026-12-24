#!/bin/sh
# =============================================================================
# setup — the animated Execute bootstrap.
#
# This is the single script a fresh project clone runs. The clone of this
# template becomes the project; this script builds the Execute runtime around
# it and then cleans itself up.
#
# Layout it produces (all under .execute/, the runtime):
#
#   .execute/
#     runtime/          source checkouts, cloned as submodules (never trash)
#     toolchain/        installed, versioned builds of tools (execute, ...)
#     void/             trash and managed runtime data (Enigama lives here)
#     temp/             scratch; removed at the end of every setup run
#
# Usage:
#   ./setup.sh [--project-type TYPE] [--name NAME] [--no-clone] [--offline]
#
# Options:
#   --project-type TYPE  nil-module | matrix-app | existing-language (default:
#                        interactive choice; non-interactive defaults to nil-module)
#   --name NAME          project name (default: this folder's name)
#   --no-clone           set up the runtime but do not clone component sources
#   --offline            never touch the network; use what is already present
#
# Exit codes: 0 success, 1 setup failure, 2 bad usage.
# =============================================================================
set -eu

# --- locate ------------------------------------------------------------------
SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
RUNTIME_DIR="$SCRIPT_DIR/.execute"
TEMP_DIR="$RUNTIME_DIR/temp"
RUNTIME_SRC_DIR="$RUNTIME_DIR/runtime"
TOOLCHAIN_DIR="$RUNTIME_DIR/toolchain"
VOID_DIR="$RUNTIME_DIR/void"
LIBRARY_DIR="$RUNTIME_DIR/library"
FILES_DIR="$RUNTIME_DIR/files"

NIL_FRAMEWORK_REPO="https://github.com/exec-software/exec-nil-framework.git"
ENIGMA_REPO="https://github.com/exec-software/exec-enigma.git"

# --- options -----------------------------------------------------------------
PROJECT_TYPE=""
PROJECT_NAME=""
CLI_READY=no
CLONE_SOURCES=yes
OFFLINE=no

while [ $# -gt 0 ]; do
    case "$1" in
        --project-type)
            shift
            [ $# -gt 0 ] || { echo "setup: --project-type needs a value" >&2; exit 2; }
            PROJECT_TYPE="$1" ;;
        --project-type=*) PROJECT_TYPE="${1#*=}" ;;
        --name)
            shift
            [ $# -gt 0 ] || { echo "setup: --name needs a value" >&2; exit 2; }
            PROJECT_NAME="$1" ;;
        --name=*) PROJECT_NAME="${1#*=}" ;;
        --no-clone) CLONE_SOURCES=no ;;
        --offline) OFFLINE=yes ;;
        -h|--help)
            sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'
            exit 0 ;;
        *) echo "setup: unknown option $1 (see --help)" >&2; exit 2 ;;
    esac
    shift
done

# --- the animation -------------------------------------------------------------
# A single rotating glyph, redrawn in place. Pure POSIX; no terminal control
# codes beyond carriage return, so it is safe in pipes and CI logs.
ANIM_FRAMES='|/-\'
ANIM_PID=""

anim_start() {
    [ -t 2 ] || return 0   # not a terminal: stay quiet
    (
        i=0
        while :; do
            i=$(( (i + 1) % 4 ))
            frame=$(printf '%s' "$ANIM_FRAMES" | cut -c$((i + 1)))
            printf '\r  %s %s' "$frame" "$1" >&2
            sleep 0.15
        done
    ) &
    ANIM_PID=$!
}

anim_stop() {
    [ -n "$ANIM_PID" ] || return 0
    kill "$ANIM_PID" 2>/dev/null || true
    wait "$ANIM_PID" 2>/dev/null || true
    printf '\r\033[K' >&2
    ANIM_PID=""
}

# Trap so the spinner never survives an error or interrupt.
trap 'anim_stop' EXIT INT TERM

say()  { printf '%s\n' "$*"; }
step() { anim_start "$1"; }
done_step() { anim_stop; printf '  ok  %s\n' "$1"; }
fail() { anim_stop; printf 'setup: %s\n' "$1" >&2; exit 1; }

# --- defaults ------------------------------------------------------------------
if [ -z "$PROJECT_NAME" ]; then
    PROJECT_NAME="$(basename "$SCRIPT_DIR")"
fi

if [ -z "$PROJECT_TYPE" ]; then
    if [ -t 0 ] && [ -t 2 ]; then
        printf 'Project type?\n'
        printf '  1) nil-module   a NIL/Ny/Matrix module or tool\n'
        printf '  2) matrix-app   a Matrix application\n'
        printf '  3) existing     an existing-language project\n'
        printf 'Choice [1]: '
        read -r choice || choice=""
        case "$choice" in
            2) PROJECT_TYPE=matrix-app ;;
            3) PROJECT_TYPE=existing ;;
            *) PROJECT_TYPE=nil-module ;;
        esac
    else
        PROJECT_TYPE=nil-module
    fi
fi

case "$PROJECT_TYPE" in
    nil-module|matrix-app|existing) ;;
    *) fail "unknown project type '$PROJECT_TYPE' (nil-module, matrix-app, existing)" ;;
esac

# --- helpers ---------------------------------------------------------------------

# clone_or_update <repo-url> <destination> <branch-or-tag>
clone_or_update() {
    repo="$1"; dest="$2"; rev="$3"
    if [ -d "$dest/.git" ]; then
        if ! git -C "$dest" fetch --quiet origin 2>/dev/null; then
            say "  warning: could not fetch $repo; using the checkout as it stands"
        fi
    else
        [ "$OFFLINE" = "no" ] || { say "  skip (offline): $repo"; return 1; }
        git clone --quiet "$repo" "$dest" || return 1
    fi

    # The requested revision has to actually be checked out. Both repositories
    # default to master today, so a failure here is silent and harmless until
    # one of them does not: the checkout would stay on whatever the clone
    # defaulted to, the toolchain would be built from the wrong source, and
    # setup would report success. Fail loudly instead.
    if ! git -C "$dest" checkout --quiet "$rev" 2>/dev/null; then
        say "  error: $repo has no revision '$rev'"
        say "         HEAD is at $(git -C "$dest" rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
        return 1
    fi
    return 0
}

# --- the setup ------------------------------------------------------------------
printf '\n'
say "Execute bootstrap — project '$PROJECT_NAME' (type: $PROJECT_TYPE)"
say "----------------------------------------------------------------"

step "creating .execute runtime layout"
mkdir -p "$RUNTIME_DIR" "$TEMP_DIR" "$RUNTIME_SRC_DIR" "$TOOLCHAIN_DIR" "$VOID_DIR" \
         "$LIBRARY_DIR" "$FILES_DIR"
# The project's own source sits beside the runtime, never inside it.
mkdir -p "$SCRIPT_DIR/code"
done_step "runtime layout ready"

# The Enigama shared database: runtime logs, runtime data, and runtime-project
# settings. Its data directory is created here; the store itself is managed by
# the execute CLI (execute enigama ...).
step "preparing Enigama runtime database"
mkdir -p "$VOID_DIR/enigama"
done_step "Enigama data directory ready"

# --- component sources ------------------------------------------------------------
# Sources live under .execute/runtime as submodules and are never moved into
# void. Builds produced from them are installed into .execute/toolchain.
if [ "$CLONE_SOURCES" = "yes" ]; then
    step "fetching NIL Framework source"
    if clone_or_update "$NIL_FRAMEWORK_REPO" "$RUNTIME_SRC_DIR/exec-nil-framework" master; then
        done_step "NIL Framework source ready"
    else
        fail "could not obtain NIL Framework source (use --offline with a pre-seeded runtime/)"
    fi

    step "fetching Enigma source"
    clone_or_update "$ENIGMA_REPO" "$RUNTIME_SRC_DIR/exec-enigma" master \
        && done_step "Enigma source ready" \
        || say "  note: Enigma source unavailable; Enigama features stay dormant until it arrives"
else
    say "  note: --no-clone; expecting components under .execute/runtime"
fi

# --- build the toolchain --------------------------------------------------------------
# Every build goes through the toolchain folder regardless of project type.
# The NIL SDK is built (or discovered) first; the execute CLI is built from it.
step "locating NIL SDK"
SDK_DIR=""
if [ -x "$RUNTIME_SRC_DIR/exec-nil-framework/sdk/nilbuild" ]; then
    SDK_DIR="$RUNTIME_SRC_DIR/exec-nil-framework/sdk"
elif [ -n "${NIL_SDK:-}" ] && [ -x "${NIL_SDK%/}/nilbuild" ]; then
    SDK_DIR="$(cd -- "${NIL_SDK%/}" && pwd)"
elif [ -x "$TOOLCHAIN_DIR/nil-sdk/bin/nilbuild" ]; then
    SDK_DIR="$TOOLCHAIN_DIR/nil-sdk/bin"
else
    done_step "no SDK found yet"
    say "  note: no NIL SDK present. Build one with:"
    say "        cd .execute/runtime/exec-nil-framework && ./scripts/build-sdk.sh"
    say "        then re-run ./setup.sh"
fi

if [ -n "$SDK_DIR" ]; then
    done_step "SDK found: $SDK_DIR"

    step "installing SDK into toolchain"
    mkdir -p "$TOOLCHAIN_DIR/nil-sdk"
    # Copy rather than symlink so the toolchain stays valid if runtime/ moves.
    rm -rf "$TOOLCHAIN_DIR/nil-sdk/bin"
    mkdir -p "$TOOLCHAIN_DIR/nil-sdk/bin"
    cp -R "$SDK_DIR"/. "$TOOLCHAIN_DIR/nil-sdk/bin/"
    done_step "SDK installed to toolchain/nil-sdk/bin"

    step "building the execute CLI"
    EXECUTE_TOOL_DIR="$SCRIPT_DIR/.execute/toolchain/execute"
    if [ -f "$EXECUTE_TOOL_DIR/nil.project.nildata" ]; then
        # The build prints its whole topological file list; keep it in a log
        # rather than in the bootstrap's output, and show the log on failure.
        BUILD_LOG="$RUNTIME_DIR/build-execute.log"
        if ( cd "$EXECUTE_TOOL_DIR" \
             && NIL_SDK="$TOOLCHAIN_DIR/nil-sdk/bin" ./scripts/build.sh --target vm ) \
                 > "$BUILD_LOG" 2>&1; then
            done_step "execute CLI built"
            CLI_READY=yes
        else
            anim_stop
            say "  note: execute CLI build FAILED. Last lines of $BUILD_LOG:"
            tail -n 15 "$BUILD_LOG" | sed 's/^/      /'
        fi
    else
        say "  note: toolchain/execute not present yet; skipping CLI build"
    fi
fi

# --- project scaffolding ---------------------------------------------------------------
step "writing project runtime config"
CONFIG_FILE="$RUNTIME_DIR/project.nildata"
if [ ! -f "$CONFIG_FILE" ]; then
    cat > "$CONFIG_FILE" <<EOF
nildata 1
object
  name is "$PROJECT_NAME"
  projectType is "$PROJECT_TYPE"
  sdk is "toolchain/nil-sdk/bin"
  enigama is "void/enigama"
end object
EOF
    done_step "runtime config written (.execute/project.nildata)"
else
    done_step "runtime config already present; kept"
fi

# --- cleanup ------------------------------------------------------------------------------
step "cleaning temp"
rm -rf "$TEMP_DIR"
mkdir -p "$TEMP_DIR"
done_step "temp cleared"

printf '\n'
say "----------------------------------------------------------------"
if [ "$CLI_READY" = "yes" ]; then
    say "Project '$PROJECT_NAME' runtime is ready."
else
    say "Project '$PROJECT_NAME' runtime is PARTIALLY set up."
fi
say ""
say "  runtime:   .execute/"
say "  sources:   .execute/runtime/   (submodules; never trash)"
say "  toolchain: .execute/toolchain/ (installed builds)"
say "  void:      .execute/void/      (trash + Enigama runtime data)"
say "  code:      code/                (this project's own source)"
say ""
if [ "$CLI_READY" = "yes" ]; then
    say "Next: .execute/toolchain/execute/scripts/execute.sh --help"
    say ""
    exit 0
fi
# Do not claim readiness or exit 0 when there is no CLI to run: the next
# command would fail, and a caller cannot tell a partial setup from a good one.
say "The execute CLI was not built, so there is nothing to run yet."
if [ -z "$SDK_DIR" ]; then
    say "No NIL SDK was found. Build one, then re-run this script:"
    say ""
    say "  cd .execute/runtime/exec-nil-framework && ./scripts/build-sdk.sh"
    say "  ./setup.sh"
else
    say "An SDK was found but the CLI build failed; see .execute/build-execute.log"
fi
say ""
exit 1