#!/bin/bash

# Script to copy kubeconfig from kubemaster to local workstation
# Auto-detects master node via SSH

# Variables

# Variables

# Variables
DEFAULT_USER="ubuntu"
REMOTE_KUBECONFIG_PATH_UBUNTU="/home/ubuntu/.kube/config"
REMOTE_KUBECONFIG_PATH_JSINGAPE="/home/jsingape/.kube/config" # Assuming path based on user
LOCAL_KUBECONFIG="$HOME/.kube/config"

# Node Configuration: Map IP to User
declare -A NODE_USERS
NODE_USERS=( 
    ["192.168.1.100"]="ubuntu" 
    ["192.168.1.170"]="jsingape" 
)

# List of potential master nodes (derived from keys of the map)
MASTER_NODES=("${!NODE_USERS[@]}")

# Ensure local .kube directory exists
mkdir -p $HOME/.kube

echo "🔍 Scanning Kubernetes master nodes..."

FIRST_MERGE=true

for NODE in "${MASTER_NODES[@]}"; do
    echo "--------------------------------------------------"
    echo "Checking $NODE..."
    
    CURRENT_USER="${NODE_USERS[$NODE]}"
    if [ -z "$CURRENT_USER" ]; then
        CURRENT_USER="$DEFAULT_USER"
    fi

    # Determine remote config path based on user (simple heuristic)
    if [ "$CURRENT_USER" == "root" ]; then
        REMOTE_KUBECONFIG="/etc/kubernetes/admin.conf"
    elif [ "$CURRENT_USER" == "ubuntu" ]; then
        REMOTE_KUBECONFIG="/home/ubuntu/.kube/config"
    else
         REMOTE_KUBECONFIG="/home/$CURRENT_USER/.kube/config"
    fi

    # Temp file for this node's config
    TEMP_CFG="$HOME/.kube/config.$NODE"
    
    echo "   User: $CURRENT_USER"
    echo "   Path: $REMOTE_KUBECONFIG"


    if ssh -o BatchMode=yes -o ConnectTimeout=5 ${CURRENT_USER}@${NODE} "test -f ${REMOTE_KUBECONFIG}"; then
        echo "✅ Found kubeconfig on $NODE. Downloading..."
        scp -q -o BatchMode=yes -o ConnectTimeout=5 ${CURRENT_USER}@${NODE}:${REMOTE_KUBECONFIG} "${TEMP_CFG}"
        
        if [ -s "${TEMP_CFG}" ]; then
            echo "🔧 Renaming context, cluster, and user to prevent collisions..."
            
            # Use sed to safely rename the entities in the isolated temp file
            # Rename Cluster: kubernetes -> cluster-$NODE
            sed -i "s/name: kubernetes$/name: cluster-$NODE/" "${TEMP_CFG}"
            sed -i "s/cluster: kubernetes$/cluster: cluster-$NODE/" "${TEMP_CFG}"
            
            # Rename User: kubernetes-admin -> user-$NODE
            sed -i "s/name: kubernetes-admin$/name: user-$NODE/" "${TEMP_CFG}"
            sed -i "s/user: kubernetes-admin$/user: user-$NODE/" "${TEMP_CFG}"
            
            # Rename Context: kubernetes-admin@kubernetes -> context-$NODE
            # (The previous sed commands might have already altered the context definition lines partially, 
            #  so we rebuild the context name purely via kubectl to be safe and clean)
            
            export KUBECONFIG="${TEMP_CFG}"
            
            # The current context name in the file might have changed due to seds, let's find it
            CURRENT_CTX=$(kubectl config current-context)
            
            # Rename the context to something clean
            kubectl config rename-context "${CURRENT_CTX}" "context-$NODE"
            
            # Verify the context checks out (points to new user/cluster names)
            # kubectl config set-context "context-$NODE" --cluster="cluster-$NODE" --user="user-$NODE"
            
            # Merge with main config
            echo "🔗 Merging into main configuration..."
            
            if [ -f "${LOCAL_KUBECONFIG}" ]; then
                # We put the NEW config first in priority so its unique definitions take precedence if any collisions remain
                KUBECONFIG="${TEMP_CFG}:${LOCAL_KUBECONFIG}" kubectl config view --flatten > "${LOCAL_KUBECONFIG}.merged"
                mv "${LOCAL_KUBECONFIG}.merged" "${LOCAL_KUBECONFIG}"
            else
                mv "${TEMP_CFG}" "${LOCAL_KUBECONFIG}"
            fi
            
            rm -f "${TEMP_CFG}"
            echo "✨ Merged $NODE successfully."
        else
            echo "⚠️  Download failed or file empty for $NODE."
        fi
    else
         echo "❌ No connectivity or kubeconfig not found on $NODE."
    fi
done

echo "--------------------------------------------------"
echo "🎉 Processing complete."
echo "Current contexts:"
kubectl config get-contexts

