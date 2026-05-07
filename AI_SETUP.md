# 蛊真人 · 本地AI对话系统 配置指南

## 概述

本游戏支持**完全离线**的 AI 驱动 NPC 对话系统。基于 Qwen2.5-1.5B-Instruct 模型，通过 llama.cpp 在本地 CPU 上运行推理。

**AI 功能完全可选** —— 如果不配置，游戏将使用预编写的文本，正常游玩不受影响。

---

## 系统要求

| 项目 | 最低配置 |
|------|----------|
| 内存 | 4 GB 可用 RAM |
| 硬盘 | 约 1.5 GB（模型文件约 1.2 GB） |
| CPU | 任何 x86_64 处理器（无需 GPU） |
| 系统 | Windows 10/11 |

---

## 文件结构

项目已内置 llama.cpp 运行时和模型目录：

```
项目根目录\
├── start_ai_server.bat   ← 一键启动脚本
├── llama\                 ← llama.cpp 运行时
│   ├── llama-server.exe
│   ├── llama.dll
│   ├── ggml-*.dll
│   └── models\
│       └── qwen2.5-1.5b-instruct-q4_k_m.gguf  ← 需自行下载
```

---

## 安装步骤

### 第一步：下载模型文件

模型文件需单独下载（约 1.2 GB）：

1. 访问 [Qwen2.5-1.5B-Instruct GGUF](https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF)
2. 下载 `qwen2.5-1.5b-instruct-q4_k_m.gguf`
3. 将文件放置到 `llama\models\` 目录

> **国内用户**: 可使用 HuggingFace 镜像站或 ModelScope 下载。

### 第二步：启动 AI 服务

1. 双击 `start_ai_server.bat`
2. 等待约 10-30 秒，直到控制台显示模型加载完成
3. 看到 `HTTP server listening` 即表示服务就绪

### 第三步：启动游戏

1. 运行游戏（Godot 项目或导出版本）
2. 游戏会自动检测 AI 服务（`http://127.0.0.1:8080`）
3. 在探索中与 NPC 对话时即可体验 AI 驱动的动态对话

---

## 快速诊断

如果不确定问题出在哪里，可以运行诊断脚本：

1. 双击 `diagnose.bat`
2. 自动检查：服务文件、模型文件、端口占用、VC++ 运行库、路径编码

根据诊断结果修复对应问题后，再重新启动 AI 服务。

---

## 验证安装

在浏览器或命令行中测试：

```
curl http://127.0.0.1:8080/v1/chat/completions ^
  -H "Content-Type: application/json" ^
  -d "{\"messages\":[{\"role\":\"user\",\"content\":\"你好\"}],\"max_tokens\":50}"
```

如果返回 JSON 格式的回复，说明服务正常。

---

## 故障排除

| 问题 | 解决方案 |
|------|----------|
| 提示"未找到模型文件" | 检查模型是否在 `llama\models\` 目录，文件名是否完全匹配 |
| 服务启动后闪退 | 检查内存是否足够（至少 4GB 空闲） |
| 游戏中对话延迟 > 3秒 | 在 `start_ai_server.bat` 中添加 `-t 4` 参数增加线程数 |
| 游戏不识别服务 | 确认防火墙未阻止 8080 端口，llama-server 窗口未关闭 |
| AI 回复乱码 | 在 `start_ai_server.bat` 中确保有 `chcp 65001` 行 |

---

## 在线 API 配置（可选）

本游戏也支持云端 AI 模型，对话质量更高，但需要网络连接和 API Key。

### OpenAI
1. 访问 [platform.openai.com/api-keys](https://platform.openai.com/api-keys)
2. 创建 API Key 并复制
3. 在游戏主菜单 → 点击左上角 AI 状态 → 后端选择 "OpenAI"
4. 填入 Key，默认模型为 `gpt-4o-mini`（便宜且快）

### Claude (Anthropic)
1. 访问 [console.anthropic.com](https://console.anthropic.com)
2. 创建 API Key
3. 后端选择 "Claude"，填入 Key

### Ollama（本地替代）
1. 安装 [Ollama](https://ollama.com) 并拉取模型：`ollama pull qwen2.5:1.5b`
2. 游戏后端选择 "Ollama"，默认地址 `http://127.0.0.1:11434`

---

## 隐私声明

- **本地模型（Llama/Ollama）**：所有对话数据完全在本地处理，不离开你的计算机。
- **在线 API（OpenAI/Claude）**：对话内容会发送到第三方服务器。请自行阅读对应服务的隐私条款。建议不要在与 NPC 对话中输入真实个人信息。
- **API Key 存储**：Key 以加密形式保存在 `user://ai_config.cfg`，存档文件中不包含 Key。加密使用设备唯一标识符衍生密钥。
- **审计日志**：AI 交互日志保存在本地，不随存档传输。可在设置面板查看最近 20 条。

---

## 安全护栏

游戏内置三层内容过滤，确保 AI 不越界：

| 层级 | 位置 | 功能 |
|------|------|------|
| 输入过滤 | 玩家发送前 | 屏蔽现代词汇、政治敏感词、角色破坏语 |
| 输出过滤 | AI 回复后 | 检测越狱、乱码、超长，自动替换为角色预设文本 |
| 世界观保护 | 输出后 | 检测是否包含蛊世界词汇，脱缰回复自动标记 |

同一 NPC 一日内违规超 3 次 → 自动降级为预设文本库，不再调用 AI。

---

## 故障排除

| 问题 | 解决方案 |
|------|----------|
| 提示"未找到模型文件" | 检查模型是否在 `llama\models\` 目录，文件名是否完全匹配 |
| 服务启动后闪退 | 检查内存是否足够（至少 4GB 空闲），安装 VC++ Redistributable |
| 游戏中对话延迟 > 3秒 | 在 `start_ai_server.bat` 中添加 `--threads 4` 参数 |
| 游戏不识别服务 | 确认防火墙未阻止 8080 端口，llama-server 窗口未关闭 |
| AI 回复乱码 | 确保 `start_ai_server.bat` 有 `chcp 65001` 行 |
| 在线 API 429 错误 | 请求频率过高，等待 1 分钟后重试（每分钟上限 20 次） |
| AI 自动切换到离线模式 | 连续 3 次健康检查失败自动切换，点击状态指示器重试连接 |
| 某个 NPC 不再回复 | 可能触发违规降级，等待下一天游戏时间自动恢复 |

## 合规使用

本 AI 系统仅用于游戏角色扮演。模型生成的所有内容均为虚构世界观下的角色对话，不代表现实立场。不得诱导 AI 生成现实敏感内容。游戏内置过滤系统会自动拦截和替换违规内容。

如使用在线 API，请遵守对应服务商的使用条款。

---

## 停止服务

- 直接关闭 `start_ai_server.bat` 的控制台窗口
- 或在游戏中通过设置面板切换后端或关闭 AI

---

## 技术说明

- **推理引擎**: llama.cpp server 模式
- **API 协议**: OpenAI Chat Completions 兼容
- **模型**: Qwen2.5-1.5B-Instruct（通义千问 1.5B 指令版）
- **量化**: Q4_K_M（4-bit 量化，质量与速度平衡）
- **上下文长度**: 4096 tokens
- **推理速度**: 典型响应 < 2 秒（取决于 CPU）
