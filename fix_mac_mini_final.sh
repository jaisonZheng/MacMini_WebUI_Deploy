#!/bin/bash
set -e

echo "=== 修复 Mac mini 配置 ==="

# 1. 设置 Ollama 监听所有接口
echo ""
echo "【1】设置 OLLAMA_HOST=0.0.0.0"
launchctl setenv OLLAMA_HOST 0.0.0.0
export OLLAMA_HOST=0.0.0.0

# 写入 .zshrc 持久化
if ! grep -q "OLLAMA_HOST" ~/.zshrc 2>/dev/null; then
    echo 'export OLLAMA_HOST=0.0.0.0' >> ~/.zshrc
fi

# 2. 重启 Ollama
echo ""
echo "【2】重启 Ollama..."
pkill ollama || true
sleep 2

# 后台启动 Ollama
nohup ollama serve > /tmp/ollama.log 2>&1 &
echo "Ollama 启动中..."
sleep 3

# 验证监听地址
echo ""
echo "【3】验证 Ollama 监听地址:"
lsof -i :11434

# 4. 创建 frpc 配置
echo ""
echo "【4】创建 frpc 配置..."
mkdir -p ~/.frp

cat > ~/.frp/frpc.toml << 'FRPCONFIG'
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
FRPCONFIG

echo "✅ frpc.toml 已创建"

# 5. 下载 frpc（如果需要）
echo ""
echo "【5】检查 frpc..."
if [ ! -f ~/.frp/frpc ]; then
    echo "下载 frpc..."
    cd /tmp
    curl -LO https://github.com/fatedier/frp/releases/download/v0.61.1/frp_0.61.1_darwin_arm64.tar.gz
    tar -xzf frp_0.61.1_darwin_arm64.tar.gz
    cp frp_0.61.1_darwin_arm64/frpc ~/.frp/
    chmod +x ~/.frp/frpc
    rm -rf frp_0.61.1_darwin_arm64*
fi
echo "✅ frpc 已就绪"

# 6. 启动 frpc
echo ""
echo "【6】启动 frpc..."
nohup ~/.frp/frpc -c ~/.frp/frpc.toml > ~/.frp/frpc.log 2>&1 &
sleep 2

# 验证
if pgrep -f "frpc -c" > /dev/null; then
    echo "✅ frpc 已启动"
    echo "日志: tail -f ~/.frp/frpc.log"
else
    echo "❌ frpc 启动失败"
    cat ~/.frp/frpc.log 2>/dev/null || true
fi

echo ""
echo "=== 完成 ==="
echo "请等待10秒，然后在服务器上验证:"
echo "  ssh -i ~/.ssh/your_key ubuntu@43.136.42.69 'curl http://localhost:6000/api/tags'"
