# AI Memory Sync - 快速参考

## 一键命令

```bash
# 初始化设置（首次使用）
bash ~/.ai-shared/skills/ai-memory-sync/setup.sh

# 手动同步一次
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh

# 查看同步状态
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh --status

# 启动监控模式（自动同步）
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh --watch

# 从 OpenClaw 导出记忆
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh --export-openclaw
```

## 日常使用

### 添加记忆

**方法 1：直接编辑（推荐）**
```bash
vim ~/.ai-shared/memory/MEMORY.md
openclaw memory index --force
```

**方法 2：通过 Claude Code**
- 在对话中说："请记住这个信息..."
- Claude Code 自动写入 MEMORY.md
- 运行同步脚本更新索引

**方法 3：通过 OpenClaw promote**
```bash
openclaw memory promote --limit 10
openclaw memory promote --apply
```

### 搜索记忆

**Claude Code：** 直接询问（记忆自动加载）

**OpenClaw：**
```bash
openclaw memory search "关键词"
```

### 检查状态

```bash
# OpenClaw 索引状态
openclaw memory status

# 文件同步状态
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh --status
```

## 目录结构

```
~/.ai-shared/
├── memory/                    ← 统一记忆存储（Markdown）
│   ├── MEMORY.md
│   └── *.md
├── skills/                    ← 统一 skills 存储
│   ├── ai-memory-sync/       ← 本 skill
│   ├── find-skills/
│   ├── frontend-slides/
│   ├── pptx/
│   └── xiaohongshu-ops/
└── README.md

符号链接：
~/.claude/projects/-Users-perryxu/memory/ → ~/.ai-shared/memory/
~/.openclaw/memory/*.md → ~/.ai-shared/memory/*.md
~/.openclaw/skills/* → ~/.ai-shared/skills/*
```

## 核心原则

### 1. Markdown 是唯一真实数据源
- 所有记忆以 Markdown 格式存储
- SQLite 只是索引，不是数据源

### 2. 单向写入（推荐）
- **Claude Code** → 写入 Markdown
- **OpenClaw** → 只读 + 索引

### 3. 定期同步
- 编辑 Markdown 后运行 `openclaw memory index --force`
- 或使用 `sync.sh --watch` 自动监控

## 读写冲突解决

### 策略 1：单向写入（当前实现）
- 只通过 Claude Code 写入 Markdown
- OpenClaw 只读取和索引
- 避免冲突

### 策略 2：文件锁（sync.sh 已实现）
- 写入前获取锁
- 写入后释放锁
- 防止并发冲突

### 策略 3：时间戳检测（sync.sh 已实现）
- 检查文件修改时间
- 只在有变化时同步
- 避免不必要的索引重建

## SQLite 到 Markdown 同步

### 问题
OpenClaw 可能生成新记忆（promote、dreaming），只存在于 SQLite 中。

### 解决方案

**方案 1：使用 promote 功能（推荐）**
```bash
# 查看待提升的记忆
openclaw memory promote --limit 10 --min-score 0.75

# 追加到 MEMORY.md
openclaw memory promote --apply
```

**方案 2：使用 REM 功能**
```bash
# 预览 REM 反思
openclaw memory rem-harness --json

# 写入 DREAMS.md
openclaw memory rem-backfill --path ~/.ai-shared/memory
```

**方案 3：手动导出**
```bash
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh --export-openclaw
```

## 自动化

### 定时同步（cron）

```bash
# 编辑 crontab
crontab -e

# 添加：每 5 分钟同步一次
*/5 * * * * bash ~/.ai-shared/skills/ai-memory-sync/sync.sh

# 或：每小时同步一次
0 * * * * bash ~/.ai-shared/skills/ai-memory-sync/sync.sh
```

### 实时监控（fswatch）

```bash
# 安装 fswatch
brew install fswatch

# 启动监控
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh --watch
```

### Git hooks

```bash
# 创建 post-commit hook
cat > ~/.ai-shared/.git/hooks/post-commit << 'EOF'
#!/bin/bash
echo "记忆已更新，同步到 OpenClaw..."
openclaw memory index --force
EOF

chmod +x ~/.ai-shared/.git/hooks/post-commit
```

## 故障排查

### 索引失败
```bash
# 检查 ollama 服务
ollama list

# 重新下载模型
ollama pull nomic-embed-text

# 重启 OpenClaw
openclaw gateway restart

# 强制重建索引
openclaw memory index --force
```

### 符号链接失效
```bash
# 检查目标文件
ls -la ~/.ai-shared/memory/

# 重新运行设置脚本
bash ~/.ai-shared/skills/ai-memory-sync/setup.sh
```

### 记忆不同步
```bash
# 检查文件修改时间
stat ~/.ai-shared/memory/MEMORY.md

# 手动同步
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh

# 查看同步状态
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh --status
```

## 最佳实践

1. **定期备份**
   ```bash
   tar -czf ~/ai-shared-backup-$(date +%Y%m%d).tar.gz ~/.ai-shared/
   ```

2. **使用 Git 版本控制**
   ```bash
   cd ~/.ai-shared
   git init
   git add .
   git commit -m "Backup memories"
   ```

3. **定期清理**
   - 每周审查 MEMORY.md
   - 删除过期或不重要的记忆
   - 运行 `openclaw memory index --force` 更新索引

4. **避免冲突**
   - 主要通过 Claude Code 编辑记忆
   - OpenClaw 主要用于搜索
   - 使用 promote 时先预览再应用

## 更多信息

详细文档：`~/.ai-shared/skills/ai-memory-sync/README.md`
