#!/bin/bash
# create-vmadmin.sh
# This script creates a limited Proxmox user who can manage VMs but not the host.

# ---------- CONFIG ----------
USERNAME="vmadmin"
GROUP="vmadmins"

# ---------- READ PASSWORD FROM CONSOLE ----------
read -s -p "Enter password for ${USERNAME}: " PASSWORD
echo
read -s -p "Confirm password: " PASSWORD2
echo
if [ "$PASSWORD" != "$PASSWORD2" ]; then
  echo "❌ Passwords do not match!"
  exit 1
fi

# ---------- CREATE GROUP ----------
pveum group add $GROUP 2>/dev/null || echo "Group $GROUP already exists"

# ---------- CREATE PVE-REALM USER (Web UI only, no SSH) ----------
pveum user add ${USERNAME}@pve --password "$PASSWORD" 2>/dev/null || echo "User ${USERNAME}@pve already exists"
pveum user modify ${USERNAME}@pve -group $GROUP

# Assign VM Admin role to all VMs
pveum aclmod /vms -group $GROUP -role PVEVMAdmin

# ---------- OPTIONAL: CREATE PAM USER (Linux + SSH) ----------
# WARNING: This gives a Linux account. Must restrict carefully.
if ! id "$USERNAME" &>/dev/null; then
  adduser --disabled-password --gecos "" $USERNAME
  echo "${USERNAME}:${PASSWORD}" | chpasswd
fi

# Add PAM user into Proxmox
pveum user add ${USERNAME}@pam 2>/dev/null || echo "User ${USERNAME}@pam already exists"
pveum user modify ${USERNAME}@pam -group $GROUP

# Restrict sudo (only allow qm/pct)
echo "$USERNAME ALL=(ALL) NOPASSWD: /usr/sbin/qm, /usr/sbin/pct" > /etc/sudoers.d/$USERNAME
chmod 440 /etc/sudoers.d/$USERNAME

echo "✅ User setup complete.
- ${USERNAME}@pve → Proxmox Web UI only (no SSH)
- ${USERNAME}@pam → Linux + SSH, restricted to qm/pct via sudo"
