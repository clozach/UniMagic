# Sourced by the test and release scripts. The Mac app carries its own copy of Node, so every
# build uses one exact version. This finds that version wherever it is installed, puts it first
# on PATH and names it in UNIMAGIC_NODE, so a newer `node` elsewhere on PATH cannot break a release.
pinned_node_version=22.21.1
pinned_node_matches() {
    [[ -n $1 && -x $1 ]] && [[ $("$1" -p process.versions.node 2>/dev/null) == "$pinned_node_version" ]]
}
if ! pinned_node_matches "${UNIMAGIC_NODE:-}"; then
    UNIMAGIC_NODE=
    while IFS= read -r candidate; do
        if pinned_node_matches "$candidate"; then UNIMAGIC_NODE=$candidate; break; fi
    done < <(type -ap node 2>/dev/null || true)
    [[ -n $UNIMAGIC_NODE ]] || for candidate in \
        "${UNIMAGIC_NODE_BIN:+$UNIMAGIC_NODE_BIN/node}" \
        "$HOME/.local/share/fnm/node-versions/v$pinned_node_version/installation/bin/node" \
        "$HOME/.nvm/versions/node/v$pinned_node_version/bin/node" \
        "$HOME/.volta/tools/image/node/$pinned_node_version/bin/node" \
        "$HOME/.asdf/installs/nodejs/$pinned_node_version/bin/node"; do
        if pinned_node_matches "$candidate"; then UNIMAGIC_NODE=$candidate; break; fi
    done
fi
if [[ -z $UNIMAGIC_NODE ]]; then
    echo "UniMagic builds with Node $pinned_node_version, and this Mac has no copy of it where the build looks. Install it (for example: fnm install $pinned_node_version), or set UNIMAGIC_NODE to its node program." >&2
    exit 1
fi
export UNIMAGIC_NODE
export PATH="$(dirname "$UNIMAGIC_NODE"):$PATH"
