#!/usr/bin/env bash
set -euo pipefail
# ===== CONFIG VARIABLES =====
LLM_USER="llm"
LLM_DIR="/opt/llama"
LLM_PORT="11434"
LLM_MODEL_PATH="/opt/llama/model.gguf"
LLM_API_KEY="change_this_internal_key"
# change after uploading model
CF_TUNNEL_NAME="llm-tunnel"
CF_CONFIG_DIR="/etc/cloudflared"
CF_CONFIG_FILE="${CF_CONFIG_DIR}/config.yml"
CF_SERVICE_NAME="cloudflared"
# ===== SYSTEM PREP =====
echo "[*] Updating system and installing base packages..."
apt update && apt upgrade -y
apt install -y git curl ufw build-essential
# ===== USER & DIRECTORIES =====
echo "[*] Creating LLM user and directories..."
if ! id -u "${LLM_USER}" >/dev/null 2>&1; then
useradd -m -s /bin/bash "${LLM_USER}"
fi
mkdir -p "${LLM_DIR}"
chown -R "${LLM_USER}:${LLM_USER}" "${LLM_DIR}"
# ===== FIREWALL =====
echo "[*] Configuring UFW..."
ufw allow OpenSSH
ufw --force enable
# ===== INSTALL LLAMA.CPP (example backend) =====
echo "[*] Installing llama.cpp..."
sudo -u "${LLM_USER}" bash <<EOF
cd "${LLM_DIR}"
if [ ! -d "${LLM_DIR}/llama.cpp" ]; then
git clone https://github.com/ggerganov/llama.cpp.git
fi
cd llama.cpp
make -j\$(nproc)
EOF
# ===== SYSTEMD SERVICE FOR LLM SERVER =====
echo "[*] Creating systemd service for LLM..."
cat >/etc/systemd/system/llm-server.service <<EOF
[Unit]
Description=Local LLM server (llama.cpp)
After=network.target[Service]
User=${LLM_USER}
WorkingDirectory=${LLM_DIR}/llama.cpp
ExecStart=${LLM_DIR}/llama.cpp/server \\
-m ${LLM_MODEL_PATH} \\
--host 127.0.0.1 \\
--port ${LLM_PORT} \\
--api-key ${LLM_API_KEY} \\
--slots 4
Restart=always
RestartSec=5
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable llm-server.service
# Do NOT start now; wait until model is present
echo "[*] LLM systemd service installed. Upload model to ${LLM_MODEL_PATH} then run:
# ===== INSTALL CLOUDFLARED =====
echo "[*] Installing cloudflared..."
curl -L --output /tmp/cloudflared.deb https://github.com/cloudflare/cloudflared/relea
dpkg -i /tmp/cloudflared.deb
rm /tmp/cloudflared.deb
mkdir -p "${CF_CONFIG_DIR}"
# We do NOT write config.yml here; it will be created after tunnel login/create.
echo "[*] Base VPS setup complete."
echo "Next steps on this server:"
echo "1) Upload your model to ${LLM_MODEL_PATH}"
echo "2) systemctl start llm-server"
echo "3) cloudflared tunnel login"
echo "4) cloudflared tunnel create ${CF_TUNNEL_NAME}"
echo "5) Configure ${CF_CONFIG_FILE} (tunnel ID, credentials-file, ingress)."
echo "6) systemctl enable --now cloudflared"
Make it executable:
chmod +x scripts/install_vps.sh
git add scripts/install_vps.sh
git commit -m "feat: add VPS bootstrap script"
git push
