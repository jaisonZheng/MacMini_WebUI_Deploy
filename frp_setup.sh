#!/bin/bash
# FRP 服务端安装脚本（在腾讯云服务器上执行）

FRP_VERSION="0.61.1"
FRP_DIR="/opt/frp"

# 下载 FRP
cd /tmp
curl -LO https://github.com/fatedier/frp/releases/download/v${FRP_VERSION}/frp_${FRP_VERSION}_linux_amd64.tar.gz
tar -xzf frp_${FRP_VERSION}_linux_amd64.tar.gz

# 安装到 /opt/frp
sudo mkdir -p ${FRP_DIR}
sudo mv frp_${FRP_VERSION}_linux_amd64/* ${FRP_DIR}/
rm -rf frp_${FRP_VERSION}_linux_amd64*

# 创建服务端配置 - 使用旧版 TOML 格式兼容 v0.61.1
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

echo "FRP Server 安装完成"
echo "Dashboard: http://43.136.42.69:7500"
echo "用户: admin, 密码: admin123"
echo ""
echo "=== 重要：Mac mini 的 frp 客户端配置 ==="
echo "请在 Mac mini 上创建 frpc.toml 文件："
echo ""
echo "serverAddr = \"43.136.42.69\""
echo "serverPort = 7000"
echo "auth.method = \"token\""
echo "auth.token = \"jaison_frp_token_2024\""
echo ""
echo "[[proxies]]"
echo "name = \"ollama\""
echo "type = \"tcp\""
echo "localIP = \"127.0.0.1\""
echo "localPort = 11434"
echo "remotePort = 6000"
