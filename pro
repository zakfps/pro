#!/bin/bash
set -e

# ===== Step 0: Dependencies =====
sudo pacman -S --needed --noconfirm archiso git base-devel

# ===== Step 1: Setup Working Directory =====
WORKDIR=~/custom-arch
mkdir -p "$WORKDIR"
cp -r /usr/share/archiso/configs/releng "$WORKDIR/releng"
cd "$WORKDIR/releng"

# ===== Step 2: Add Packages =====
cat <<EOF >> packages.x86_64
vim
nano
htop
git
wget
curl
bash-completion
zsh
tmux
neofetch
fastfetch
brave
libreoffice-fresh
plasma
spectacle
gwenview
kde-applications
networkmanager
wireguard-tools
ufw
fail2ban
openssh
sudo
EOF

# ===== Step 3: Add Dotfiles =====
mkdir -p airootfs/etc/skel
cat <<'EOF' > airootfs/etc/skel/.bashrc
alias ll='ls -lah'
export EDITOR=nano
export PATH=$HOME/bin:$PATH
neofetch
EOF

cat <<'EOF' > airootfs/etc/skel/.zshrc
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
plugins=(git)
source $ZSH/oh-my-zsh.sh
alias ll='ls -lah'
EOF

cat <<'EOF' > airootfs/etc/skel/.vimrc
set number
syntax on
set tabstop=4
set shiftwidth=4
set expandtab
set cursorline
EOF

cat <<'EOF' > airootfs/etc/skel/.gitconfig
[user]
    name = Your Name
    email = your.email@example.com
[core]
    editor = vim
[color]
    ui = auto
[alias]
    st = status
    co = checkout
    br = branch
EOF

# ===== Step 4: Add First-Boot Setup Script =====
cat <<'EOF' > airootfs/root/setup.sh
#!/bin/bash
# Enable NetworkManager
systemctl enable NetworkManager

# Set DNS to Cloudflare
echo "nameserver 1.1.1.1" > /etc/resolv.conf

# Install yay from AUR
cd /tmp
git clone https://aur.archlinux.org/yay.git
cd yay
makepkg -si --noconfirm

# Enable WireGuard if config exists
if [ -f /etc/wireguard/wg0.conf ]; then
    systemctl enable wg-quick@wg0
fi

# Enable firewall and fail2ban
ufw enable
systemctl enable fail2ban

# Disable the service after running once
systemctl disable firstboot-setup.service

echo "✅ First boot setup complete!"
EOF
chmod +x airootfs/root/setup.sh

# ===== Step 5: Add Systemd Service for First Boot =====
mkdir -p airootfs/etc/systemd/system
cat <<'EOF' > airootfs/etc/systemd/system/firstboot-setup.service
[Unit]
Description=Run first boot setup
After=network.target

[Service]
Type=oneshot
ExecStart=/root/setup.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

# Enable service
echo "Enabling first boot service..."
mkdir -p airootfs/etc/systemd/system/multi-user.target.wants
ln -s /etc/systemd/system/firstboot-setup.service airootfs/etc/systemd/system/multi-user.target.wants/firstboot-setup.service

# ===== Step 6: Build the ISO =====
OUTDIR="$WORKDIR/out"
mkdir -p "$OUTDIR"
echo "Building ISO..."
sudo mkarchiso -v -w "$WORKDIR/work" -o "$OUTDIR" .

# ===== Step 7: Write ISO to USB =====
echo "List your USB devices:"
lsblk
read -p "Enter your USB device (e.g., /dev/sdX) to write the ISO: " USB
sudo dd if="$OUTDIR/archlinux-*.iso" of="$USB" bs=4M status=progress
sync

echo "✅ Fully automated Arch ISO created and written to $USB"
echo "Boot from it and everything will set up automatically!"
