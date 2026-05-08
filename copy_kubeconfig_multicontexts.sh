#!/bin/bash
# Copies kubeconfig from one or more remote Kubernetes master nodes and merges
# all contexts into ~/.kube/config on the local machine.

set -uo pipefail

LOCAL_KUBECONFIG="$HOME/.kube/config"

# Map remote node IP → SSH username. Uncomment / add entries as needed.
declare -A NODE_USERS=(
    ["10.0.0.181"]="ubuntu"
#   ["192.168.1.170"]="jsingape"
)

# ─────────────────────────────────────────────────────────────────────────────

remote_config_path() {
    local user="$1"
    if [ "$user" = "root" ]; then
        echo "/etc/kubernetes/admin.conf"
    else
        echo "/home/${user}/.kube/config"
    fi
}

mkdir -p "$HOME/.kube"
# Clear any inherited KUBECONFIG so kubectl reads only what we pass explicitly
unset KUBECONFIG

echo "Scanning Kubernetes master nodes..."

for NODE in "${!NODE_USERS[@]}"; do
    echo "--------------------------------------------------"
    echo "Checking $NODE..."

    USER="${NODE_USERS[$NODE]}"
    REMOTE_PATH="$(remote_config_path "$USER")"
    TEMP_CFG=$(mktemp "$HOME/.kube/kubeconfig.XXXXXX")

    echo "  User : $USER"
    echo "  Path : $REMOTE_PATH"

    # ── Connectivity + existence check ──────────────────────────────────────
    if ! ssh -o BatchMode=yes -o ConnectTimeout=5 "${USER}@${NODE}" \
             "test -f ${REMOTE_PATH}" 2>/dev/null; then
        echo "  No connectivity or kubeconfig not found — skipping."
        rm -f "$TEMP_CFG"
        continue
    fi

    # ── Download ────────────────────────────────────────────────────────────
    if ! scp -q -o BatchMode=yes -o ConnectTimeout=5 \
             "${USER}@${NODE}:${REMOTE_PATH}" "$TEMP_CFG"; then
        echo "  SCP failed — skipping."
        rm -f "$TEMP_CFG"
        continue
    fi

    if [ ! -s "$TEMP_CFG" ]; then
        echo "  Downloaded file is empty — skipping."
        rm -f "$TEMP_CFG"
        continue
    fi

    echo "  Downloaded kubeconfig."

    # ── Rename entities to avoid merge collisions ───────────────────────────
    echo "  Renaming cluster / user / context to prevent collisions..."

    # Read the actual names from the downloaded config (don't assume kubernetes/kubernetes-admin)
    ORIG_CLUSTER=$(KUBECONFIG="$TEMP_CFG" kubectl config view \
                    -o jsonpath='{.clusters[0].name}' 2>/dev/null)
    ORIG_USER=$(KUBECONFIG="$TEMP_CFG" kubectl config view \
                    -o jsonpath='{.users[0].name}' 2>/dev/null)
    ORIG_CTX=$(KUBECONFIG="$TEMP_CFG" kubectl config current-context 2>/dev/null)

    if [ -z "$ORIG_CLUSTER" ] || [ -z "$ORIG_USER" ] || [ -z "$ORIG_CTX" ]; then
        echo "  Could not parse kubeconfig entries — skipping."
        rm -f "$TEMP_CFG"
        continue
    fi

    NEW_CLUSTER="cluster-${NODE}"
    NEW_USER="user-${NODE}"
    NEW_CTX="context-${NODE}"

    # kubectl has no rename sub-command for clusters/users; sed is the right tool here.
    # Anchoring with 'name:'/'cluster:'/'user:' + end-of-line avoids hitting cert data or URLs.
    sed -i \
        -e "s/name: ${ORIG_CLUSTER}$/name: ${NEW_CLUSTER}/" \
        -e "s/cluster: ${ORIG_CLUSTER}$/cluster: ${NEW_CLUSTER}/" \
        -e "s/name: ${ORIG_USER}$/name: ${NEW_USER}/" \
        -e "s/user: ${ORIG_USER}$/user: ${NEW_USER}/" \
        "$TEMP_CFG"

    # kubectl config rename-context is safe to use for the context entry
    KUBECONFIG="$TEMP_CFG" kubectl config rename-context "$ORIG_CTX" "$NEW_CTX"

    # ── Merge into local config ─────────────────────────────────────────────
    echo "  Merging into $LOCAL_KUBECONFIG..."

    MERGED=$(mktemp "$HOME/.kube/merged.XXXXXX")

    if [ -f "$LOCAL_KUBECONFIG" ] && [ -s "$LOCAL_KUBECONFIG" ]; then
        # TEMP_CFG listed first so its entries take precedence on any name collision
        if ! KUBECONFIG="${TEMP_CFG}:${LOCAL_KUBECONFIG}" \
                kubectl config view --flatten > "$MERGED"; then
            echo "  Merge failed — local config left unchanged."
            rm -f "$TEMP_CFG" "$MERGED"
            continue
        fi
    else
        cp "$TEMP_CFG" "$MERGED"
    fi

    mv "$MERGED" "$LOCAL_KUBECONFIG"
    rm -f "$TEMP_CFG"

    echo "  Merged $NODE successfully."
done

echo "--------------------------------------------------"
echo "Done. Current contexts:"
KUBECONFIG="$LOCAL_KUBECONFIG" kubectl config get-contexts
