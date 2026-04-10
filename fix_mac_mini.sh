#!/bin/bash
# 在 Mac mini 上执行此脚本
# 用途：启动 frp 客户端连接腾讯云服务器

set -e

echo "=== Mac mini FRP 客户端配置 ==="

# 1. 检查并设置 Ollama 监听所有接口
echo ""
echo "【步骤1】检查 Ollama 环境变量..."

# 检查当前设置
CURRENT_HOST=${OLLAMA_HOST:-"未设置"}
echo "当前 OLLAMA_HOST: $CURRENT_HOST"

# 设置环境变量（需要写入 ~/.zshrc 持久化）
if ! grep -q "OLLAMA_HOST=0.0.0.0" ~/.zshrc 2>/dev/null; then
    echo "export OLLAMA_HOST=0.0.0.0" >> ~/.zshrc
    echo "✅ 已添加 OLLAMA_HOST=0.0.0.0 到 ~/.zshrc"
fi

# 立即生效
export OLLAMA_HOST=0.0.0.0
launchctl setenv OLLAMA_HOST 0.0.0.0 2>/dev/null || true

# 2. 检查 Ollama 运行状态
echo ""
echo "【步骤2】检查 Ollama 状态..."

if pgrep -x "ollama" > /dev/null; then
    echo "✅ Ollama 正在运行"
    echo "监听地址:"
    lsof -i :11434 2>/dev/null || netstat -an | grep 11434 || echo "  无法检测端口"

    # 检查是否监听 0.0.0.0
    if lsof -i :11434 | grep -q "0.0.0.0"; then
        echo "✅ Ollama 正确监听 0.0.0.0:11434"
    else
        echo "⚠️  Ollama 可能只监听 127.0.0.1，需要重启"
        echo ""
        echo "请执行:"
        echo "  pkill ollama"
        echo "  ollama serve &"
        echo ""
        read -p "是否现在重启 Ollama? (y/n) " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            pkill ollama || true
            sleep 2
            ollama serve &
            sleep 3
        fi
    fi
else
    echo "❌ Ollama 未运行，正在启动..."
    ollama serve &
    sleep 3
fi

# 3. 下载并配置 frpc
echo ""
echo "【步骤3】配置 frp 客户端..."

FRP_DIR="$HOME/.frp"
mkdir -p "$FRP_DIR"

# 创建配置文件
cat > "$FRP_DIR/frpc.toml" << 'EOF'
serverAddr = "43.136.42.69"
serverPort = 7000
auth.method = "token"
auth.token = "jaison_frp_token_2024"

[[proxies]]
name = "ollama"
type = "tcp"
localIP = "127.0.0.1"
localPort = 11434
remotePort = 6000
EOF

echo "✅ frpc.toml 已创建"

# 下载 frpc（如果需要）
ARCH=$(uname -m)
if [ "$ARCH" = "arm64" ]; then
    FRP_FILE="frp_0.61.1_darwin_arm64"
else
    FRP_FILE="frp_0.61.1_darwin_amd64"
fi

if [ ! -f "$FRP_DIR/frpc" ]; then
    echo "正在下载 frpc..."
    cd /tmp
    curl -LO "https://github.com/fatedier/frp/releases/download/v0.61.1/${FRP_FILE}.tar.gz"
    tar -xzf "${FRP_FILE}.tar.gz"
    cp "${FRP_FILE}/frpc" "$FRP_DIR/"
    chmod +x "$FRP_DIR/frpc"
    rm -rf "${FRP_FILE}" "${FRP_FILE}.tar.gz"
    echo "✅ frpc 下载完成"
else
    echo "✅ frpc 已存在"
fi

# 4. 停止已有的 frpc
echo ""
echo "【步骤4】启动 frp 客户端..."

if pgrep -f "frpc -c" > /dev/null; then
    echo "停止已有的 frpc..."
    pkill -f "frpc -c" || true
    sleep 1
fi

# 5. 启动 frpc
echo "启动 frpc..."
nohup "$FRP_DIR/frpc" -c "$FRP_DIR/frpc.toml" > "$FRP_DIR/frpc.log" 2>&1 &
sleep 2

if pgrep -f "frpc -c" > /dev/null; then
    echo "✅ frpc 启动成功"
    echo "日志: tail -f ~/.frp/frpc.log"
else
    echo "❌ frpc 启动失败，查看日志:"
    cat "$FRP_DIR/frpc.log" 2>/dev/null || echo "无日志文件"
fi

# 6. 验证连接
echo ""
echo "【步骤5】验证连接..."
echo "等待连接建立..."
sleep 3

echo ""
echo "=== 配置完成 ==="
echo ""
echo "请检查腾讯云服务器上端口 6000 是否开放:"
echo "  ssh -i ~/.ssh/tencent_ubuntu ubuntu@43.136.42.69 'curl -s http://localhost:6000/api/tags'"
echo ""
echo "现在访问 http://ollama.jaison.ink 应该可以看到模型了"
echo ""
echo "查看 frpc 日志: tail -f ~/.frp/frpc.log"
