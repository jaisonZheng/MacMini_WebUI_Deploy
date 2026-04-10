# Tailscale 导致 FRP 连接失败问题分析报告

## 问题概述

在 Mac mini 上配置 FRP 客户端连接腾讯云服务器时，frpc 无法正常连接到 frps，报错 `i/o deadline reached`。

## 环境信息

| 组件 | 版本/配置 | 位置 |
|------|----------|------|
| frpc | 0.61.1 / 0.68.0 | Mac mini (M2 Pro) |
| frps | 0.61.1 | 腾讯云服务器 (43.136.42.69) |
| Tailscale | 已安装并运行 | Mac mini |
| 网络 | 内网穿透工具 | Tailscale 虚拟网卡 |

## 问题现象

### 错误日志
```
2026-04-10 10:44:37.094 [I] try to connect to server...
2026-04-10 10:44:47.132 [W] connect to server error: i/o deadline reached
login to the server failed: i/o deadline reached
```

### 测试验证
1. **TCP 连接测试成功**：`nc -zv 43.136.42.69 7000` 显示连接成功
2. **本地测试成功**：在服务器上运行 frpc 连接本地 frps 正常
3. **跨网络失败**：从 Mac mini 连接总是超时

## 根本原因分析

### 1. Tailscale 网络劫持

Tailscale 创建了虚拟网卡 `utun*`，并修改了系统路由表，将所有流量优先路由到 Tailscale 网络。

```bash
# Tailscale 路由典型特征
default via 100.x.x.x dev utun3  # Tailscale 虚拟网卡
```

### 2. FRP 协议特性

FRP 使用自定义二进制协议，包含以下特征：
- 长连接 TCP 会话
- 自定义心跳包机制
- 协议握手阶段需要特定时序

### 3. 冲突原因

| 冲突点 | 说明 |
|--------|------|
| MTU 问题 | Tailscale 封装导致数据包分片 |
| 路由环路 | 流量被错误路由到 Tailscale 网络 |
| 防火墙拦截 | Tailscale ACL 可能阻止未知协议 |
| 时序问题 | 额外封装层导致协议握手超时 |

## 解决方案对比

### 方案 1：退出 Tailscale（不推荐）
```bash
# 临时退出
sudo tailscale down
```
**缺点**：失去 Tailscale 内网访问能力

### 方案 2：使用 SSH 隧道替代（已采用）
```bash
autossh -M 20000 -N -R 6000:127.0.0.1:11434 ubuntu@43.136.42.69
```
**优点**：
- 与 Tailscale 兼容
- SSH 协议更稳定
- 自动重连机制成熟

**缺点**：
- 需要维护 SSH 连接
- 带宽开销略大

### 方案 3：配置 Tailscale 分流
```bash
# 配置 Tailscale 不代理 FRP 流量
sudo tailscale up --accept-routes=false --advertise-routes=""
```
**缺点**：配置复杂，可能影响其他功能

## 最终解决方案

采用 **SSH 反向隧道 + autossh** 方案：

1. **安装 autossh**
   ```bash
   brew install autossh
   ```

2. **启动持久化隧道**
   ```bash
   autossh -M 20000 -N -R 6000:127.0.0.1:11434 \
     -o ServerAliveInterval=30 \
     -o ServerAliveCountMax=3 \
     ubuntu@43.136.42.69
   ```

3. **配置开机自启**（plist 文件已创建）
   ```bash
   launchctl load ~/Library/LaunchAgents/com.jaison.ollama-tunnel.plist
   ```

## 验证结果

```bash
# Mac mini 本地
$ curl http://127.0.0.1:11434/api/tags
{"models": [...]}  # 成功

# 腾讯云服务器
$ curl http://localhost:6000/api/tags
{"models": [...]}  # 成功

# WebUI 访问
http://ollama.jaison.ink  # 正常显示，模型可用
```

## 建议

1. **监控隧道状态**：可通过 `pgrep autossh` 检查进程
2. **日志排查**：查看 `/tmp/ollama-tunnel.log`
3. **如需 FRP**：考虑在 Tailscale 虚拟网络内部署 frps

## 结论

Tailscale 的虚拟网络层与 FRP 自定义协议存在兼容性问题，建议使用 SSH 隧道作为替代方案，兼具稳定性和自动恢复能力。
