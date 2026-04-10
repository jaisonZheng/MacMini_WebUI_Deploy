#!/bin/bash
# Open WebUI 部署脚本（在腾讯云服务器上执行）

set -e

echo "=== 开始部署 Open WebUI ==="

# 安装 Python 和 Node.js
sudo apt update
sudo apt install -y python3 python3-pip python3-venv nodejs npm

# 创建目录
sudo mkdir -p /opt/open-webui
cd /opt/open-webui

# 设置权限
sudo chown -R ubuntu:ubuntu /opt/open-webui

# 创建 Python 虚拟环境
cd /opt/open-webui/backend
python3 -m venv venv
source venv/bin/activate

# 安装 Python 依赖（使用国内镜像加速）
pip install --upgrade pip -i https://pypi.tuna.tsinghua.edu.cn/simple
pip install -r requirements.txt -i https://pypi.tuna.tsinghua.edu.cn/simple

echo "=== Python 依赖安装完成 ==="

# 构建前端
cd /opt/open-webui
npm install --registry=https://registry.npmmirror.com
npm run build

echo "=== 前端构建完成 ==="

# 创建环境变量文件
sudo tee /opt/open-webui/.env > /dev/null << 'EOF'
# Open WebUI 配置
PORT=3000
HOST=0.0.0.0

# Ollama 配置（通过 frp 连接 Mac mini 的 Ollama）
OLLAMA_API_BASE_URL=http://localhost:6000/api

# 禁用认证（可选，如果要公开访问建议启用）
WEBUI_AUTH=False

# 其他配置
WEBUI_NAME=Ollama WebUI
DEFAULT_MODELS=llama3.2:latest
EOF

echo "=== 配置文件创建完成 ==="

# 创建启动脚本
sudo tee /opt/open-webui/start.sh > /dev/null << 'EOF'
#!/bin/bash
cd /opt/open-webui/backend
source venv/bin/activate
export $(cat /opt/open-webui/.env | xargs)
python -m uvicorn main:app --host 0.0.0.0 --port 3000
EOF

sudo chmod +x /opt/open-webui/start.sh

# 创建 systemd 服务
sudo tee /etc/systemd/system/open-webui.service > /dev/null << EOF
[Unit]
Description=Open WebUI
After=network.target

[Service]
Type=simple
User=ubuntu
WorkingDirectory=/opt/open-webui
ExecStart=/opt/open-webui/start.sh
Restart=always
RestartSec=5
Environment=PATH=/opt/open-webui/backend/venv/bin:/usr/local/bin:/usr/bin:/bin

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable open-webui

echo "=== Open WebUI 部署完成 ==="
echo "启动命令: sudo systemctl start open-webui"
echo "查看状态: sudo systemctl status open-webui"
echo "日志查看: sudo journalctl -u open-webui -f"
