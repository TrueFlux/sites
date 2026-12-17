#!/bin/sh
# Builds the TrueFlux static server from a fresh Debian 13 droplet.
#
# Paste this whole file into the droplet's "User data" when creating it, and
# it runs once, as root, on first boot. Progress is logged to
# /var/log/cloud-init-output.log. It's safe to run again by hand.
#
# Afterwards, deploy this repo's Caddy config with bin/deploy and the sites
# with their own bin/deploy; see the README.

set -eu

ADMIN_USER=phil
ADMIN_KEY='ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIE+FbFRDsUutOt2S8VhAIfV5CVxm2FTUIXK30F/h8rmj phil@static.trueflux.agency 2026-12'
DEPLOY_KEY='ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMVpdirccXSX1dbO012E0CYsXFABssHDYPHvjkGnYP+i deploy@static.trueflux.agency 2026-12'

export DEBIAN_FRONTEND=noninteractive

# --- Packages -------------------------------------------------------------

apt-get update
apt-get -y upgrade
apt-get install -y curl gnupg debian-keyring debian-archive-keyring apt-transport-https \
  rsync ufw unattended-upgrades

# Caddy's official package, not Debian's (which is years behind and can't
# take DNS plugins).
if [ ! -f /etc/apt/sources.list.d/caddy-stable.list ]; then
  curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key \
    | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt \
    > /etc/apt/sources.list.d/caddy-stable.list
  apt-get update
fi
apt-get install -y caddy

# Swap in a build with the Cloudflare DNS plugin, which wildcard
# certificates need. Diverting the packaged binary keeps apt upgrades of
# Caddy from replacing it; caddy upgrade updates the plugin build.
if [ ! -f /usr/bin/caddy.custom ]; then
  curl -sSfLo /tmp/caddy \
    "https://caddyserver.com/api/download?os=linux&arch=$(dpkg --print-architecture)&p=github.com/caddy-dns/cloudflare"
  chmod 755 /tmp/caddy
  dpkg-divert --divert /usr/bin/caddy.default --rename /usr/bin/caddy
  mv /tmp/caddy /usr/bin/caddy.custom
  update-alternatives --install /usr/bin/caddy caddy /usr/bin/caddy.default 10
  update-alternatives --install /usr/bin/caddy caddy /usr/bin/caddy.custom 50
fi

# The Cloudflare API token, once there is one, goes in
# /etc/caddy/cloudflare.env as CLOUDFLARE_API_TOKEN=... (root only). The
# leading "-" lets Caddy start while it doesn't exist yet.
mkdir -p /etc/systemd/system/caddy.service.d
cat > /etc/systemd/system/caddy.service.d/cloudflare.conf <<'CONF'
[Service]
EnvironmentFile=-/etc/caddy/cloudflare.env
CONF
systemctl daemon-reload

# --- Users ----------------------------------------------------------------

add_user_with_key() {
  id "$1" >/dev/null 2>&1 || adduser --disabled-password --gecos "" "$1"
  install -d -m 700 -o "$1" -g "$1" "/home/$1/.ssh"
  printf '%s\n' "$2" > "/home/$1/.ssh/authorized_keys"
  chown "$1:$1" "/home/$1/.ssh/authorized_keys"
  chmod 600 "/home/$1/.ssh/authorized_keys"
}

# Admin: full sudo, key only (no password to forget).
add_user_with_key "$ADMIN_USER" "$ADMIN_KEY"
usermod -aG sudo "$ADMIN_USER"
printf '%s ALL=(ALL) NOPASSWD:ALL\n' "$ADMIN_USER" > /etc/sudoers.d/10-admin
chmod 440 /etc/sudoers.d/10-admin

# Deploy: CI and bin/deploy. Writes the Caddy config and site files through
# the caddy group, and may only reload Caddy.
add_user_with_key deploy "$DEPLOY_KEY"
usermod -aG caddy deploy
printf 'deploy ALL=(root) NOPASSWD: /usr/bin/systemctl reload caddy, /bin/systemctl reload caddy\n' \
  > /etc/sudoers.d/20-deploy
chmod 440 /etc/sudoers.d/20-deploy
visudo -c

# --- Caddy directories ----------------------------------------------------

chown root:caddy /etc/caddy /usr/share/caddy
chmod 770 /etc/caddy
chmod 775 /usr/share/caddy
rm -f /usr/share/caddy/index.html

# --- Hardening ------------------------------------------------------------

# SSH: keys only, no root login. The DigitalOcean console still works for
# emergencies.
cat > /etc/ssh/sshd_config.d/10-trueflux.conf <<'CONF'
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
CONF
sshd -t
systemctl reload ssh

# Firewall: SSH and web only (443/udp for HTTP/3).
ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443/tcp
ufw allow 443/udp
ufw --force enable

# Install security updates automatically.
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'CONF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
CONF

systemctl restart caddy
echo "TrueFlux static server setup complete: $(caddy version)"
