#!/bin/sh

# A simple script to create a new user with sudo privileges.
# This script must be run as root.

# --- Security Check ---
# Check if the script is being run with root privileges.
# 'id -u' returns the user ID. Root's UID is 0.
if [ "$(id -u)" -ne 0 ]; then
    echo "This script must be run as root. Please use 'sudo'."
    exit 1
fi

# --- User Input ---
# Prompt the user for the new username.
printf "Enter the username for the new user: "
read username

# --- Validation ---
# Check if the username is empty.
if [ -z "$username" ]; then
    echo "Error: Username cannot be empty. Exiting."
    exit 1
fi

# Check if a user with that name already exists.
# We use standard redirection >/dev/null 2>&1 instead of &>
if id "$username" >/dev/null 2>&1; then
    echo "User '$username' already exists."
    printf "Do you want to reset the password for '$username'? [y/N] "
    read reset_confirm
    
    case "$reset_confirm" in
        [Yy]*)
            echo "Resetting password for '$username'..."
            passwd "$username"
            ;;
        *)
            # Do nothing if not yes
            ;;
    esac
else
    # --- Main Logic ---
    # 1. Create the new user.
    #    -m: Creates the user's home directory (/home/$username).
    #    -s /bin/bash: Sets the default shell to Bash (explicitly requested shell, acceptable even in sh script).
    echo "Creating user '$username'..."
    useradd -m -s /bin/bash "$username"
    
    # 2. Set the password for the new user.
    echo "Setting password for '$username'..."
    passwd "$username"
fi

# 3. Add the user to the 'sudo' group.
#    On most Debian/Ubuntu-based systems, this group is 'sudo'.
#    -aG: Appends the user (-a) to the specified supplementary group (-G).
echo "Adding '$username' to the 'sudo' group..."
usermod -aG sudo "$username"

# --- Confirmation ---
# Display a success message.
echo "---------------------------------------------------"
echo "Success! User '$username' has been created with sudo privileges."
echo "You can now log in as this user and use 'sudo'."
echo "---------------------------------------------------"

exit 0
