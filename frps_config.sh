#!/bin/bash
# 在腾讯云服务器上配置 frp server

FRP_DIR="/opt/frp"

# 创建服务端配置
sudo tee ${FRP_DIR}/frps.toml > /dev/null << 'EOF'
bindPort = 7000
auth.method = "token"
auth.token = "jaison_frp_token_2024"

# Dashboard 配置
dashboardPort = 7500
dashboardUser = "admin"
dashboardPwd = "admin123"
EOF

# 创建 systemd 服务
sudo tee /etc/systemd/system/frps.service > /dev/null << EOF
[Unit]
Description=FRP Server
After=network.target

[Service]
Type=simple
ExecStart=${FRP_DIR}/frps -c ${FRP_DIR}/frps.toml
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable frps
sudo systemctl start frps

echo "FRP Server 配置完成"
echo "Dashboard: http://43.136.42.69:7500"
echo "用户: admin, 密码: admin123"
