# AI Memory Sync - Claude Code 与 OpenClaw 记忆同步工具

## 概述

这个 skill 用于统一管理 Claude Code 和 OpenClaw 的记忆（memory）和技能（skills），解决两个 AI 系统的数据共享和同步问题。

## 问题背景

### 原始状态
- **Claude Code memory**: `~/.claude/projects/-Users-perryxu/memory/*.md` (Markdown 格式)
- **OpenClaw memory**: `~/.openclaw/memory/main.sqlite` (SQLite 数据库)
- **Claude Code skills**: 无独立 skills 目录
- **OpenClaw skills**: `~/.openclaw/skills/` 和 `~/.agents/skills/`

### 核心挑战

1. **格式不兼容**
   - Claude Code 使用 Markdown 文件，人类可读
   - OpenClaw 使用 SQLite + 向量嵌入，支持语义搜索

2. **数据重复**
   - 两个系统维护各自的记忆副本
   - Skills 在多个位置重复存储

3. **同步困难**
   - 修改一处，另一处不会自动更新
   - 容易导致记忆不一致

## 解决方案

### 架构设计

```
~/.ai-shared/                    ← 统一存储中心
├── memory/                      ← 记忆文件（Markdown 格式）
│   ├── MEMORY.md
│   └── *.md
└── skills/                      ← 技能目录
    ├── find-skills/
    ├── frontend-slides/
    ├── pptx/
    └── xiaohongshu-ops/

通过符号链接连接到各系统：

Claude Code:
~/.claude/projects/-Users-perryxu/memory/ → ~/.ai-shared/memory/

OpenClaw:
~/.openclaw/memory/MEMORY.md → ~/.ai-shared/memory/MEMORY.md
~/.openclaw/skills/* → ~/.ai-shared/skills/*
```

### 关键技术决策

#### 1. Markdown 作为唯一真实数据源

**原因：**
- 人类可读可编辑
- 版本控制友好（Git）
- 跨系统兼容性好
- 简单可靠

**实现：**
- 所有记忆以 Markdown 格式存储在 `~/.ai-shared/memory/`
- Claude Code 直接读取 Markdown
- OpenClaw 将 Markdown 索引到 SQLite（只读索引，不写回）

#### 2. SQLite 作为只读索引

**OpenClaw 的 SQLite 数据库定位：**
- **不是**数据源，而是 Markdown 的索引
- 用于向量搜索和语义检索
- 定期从 Markdown 重建索引

**同步策略：**
```
Markdown (真实数据)
    ↓
    索引
    ↓
SQLite (只读索引)
```

#### 3. 符号链接实现共享

**优势：**
- 操作系统级别的文件共享
- 零延迟同步
- 不占用额外存储空间
- 修改一处，所有链接自动生效

## 读写冲突解决方案

### 问题分析

两个系统可能同时修改同一个 Markdown 文件，导致：
1. 文件损坏
2. 数据丢失
3. 索引不一致

### 解决策略

#### 策略 1: 单向写入原则（推荐）

**规则：**
- **只有 Claude Code 可以写入 Markdown 文件**
- OpenClaw 只读取和索引 Markdown
- OpenClaw 的新记忆通过 Claude Code 写入

**实现：**
```bash
# OpenClaw 记忆目录设置为只读（可选）
chmod 444 ~/.openclaw/memory/*.md

# 或者通过配置禁用 OpenClaw 的记忆写入
# 在 openclaw.json 中设置 memory 为只读模式
```

**工作流程：**
1. 用户通过 Claude Code 添加/修改记忆
2. Claude Code 写入 `~/.ai-shared/memory/MEMORY.md`
3. 运行 `openclaw memory index --force` 更新索引
4. OpenClaw 可以搜索最新记忆

#### 策略 2: 文件锁机制（高级）

如果需要两个系统都能写入，使用文件锁：

```bash
#!/bin/bash
# 写入前获取锁
LOCKFILE="/tmp/ai-memory.lock"

# 获取锁（最多等待 10 秒）
exec 200>"$LOCKFILE"
flock -w 10 200 || exit 1

# 写入操作
echo "新记忆内容" >> ~/.ai-shared/memory/MEMORY.md

# 释放锁
flock -u 200
```

#### 策略 3: 时间戳检测（推荐用于索引同步）

OpenClaw 在索引前检查文件修改时间：

```bash
# 检查文件是否被修改
if [ ~/.ai-shared/memory/MEMORY.md -nt ~/.openclaw/memory/main.sqlite ]; then
    echo "检测到记忆文件更新，重新索引..."
    openclaw memory index --force
fi
```

### 自动同步脚本

创建一个监控脚本，自动检测 Markdown 变化并更新索引：

```bash
#!/bin/bash
# ~/.ai-shared/scripts/auto-sync-memory.sh

MEMORY_DIR="$HOME/.ai-shared/memory"
LAST_SYNC_FILE="$HOME/.openclaw/memory/.last-sync"

# 获取最新修改时间
LATEST_MTIME=$(find "$MEMORY_DIR" -name "*.md" -type f -exec stat -f %m {} \; | sort -n | tail -1)

# 读取上次同步时间
if [ -f "$LAST_SYNC_FILE" ]; then
    LAST_SYNC=$(cat "$LAST_SYNC_FILE")
else
    LAST_SYNC=0
fi

# 如果有更新，重新索引
if [ "$LATEST_MTIME" -gt "$LAST_SYNC" ]; then
    echo "检测到记忆更新，重新索引..."
    openclaw memory index --force
    echo "$LATEST_MTIME" > "$LAST_SYNC_FILE"
    echo "索引完成"
fi
```

设置定时任务：
```bash
# 每 5 分钟检查一次
*/5 * * * * ~/.ai-shared/scripts/auto-sync-memory.sh
```

## SQLite 到 Markdown 的同步问题

### 问题描述

OpenClaw 可能通过以下功能生成新记忆：
- `openclaw memory promote` - 提升短期记忆到长期记忆
- Dreaming 功能 - 自动整理和提炼记忆
- REM 反思 - 生成深度记忆

这些记忆可能只存在于 SQLite 中，需要同步回 Markdown。

### 解决方案

#### 方案 1: 配置 OpenClaw 直接写入 Markdown（推荐）

OpenClaw 的 `memory promote` 功能支持直接追加到 MEMORY.md：

```bash
# 查看待提升的短期记忆
openclaw memory promote --limit 10 --min-score 0.75

# 将高分记忆追加到 MEMORY.md
openclaw memory promote --apply
```

**配置：**
```json
// ~/.openclaw/openclaw.json
{
  "plugins": {
    "entries": {
      "memory-core": {
        "enabled": true,
        "config": {
          "dreaming": {
            "enabled": true,
            "storage": {
              "mode": "both",  // 同时写入 SQLite 和 Markdown
              "separateReports": false
            }
          }
        }
      }
    }
  }
}
```

#### 方案 2: 定期导出 SQLite 记忆到 Markdown

创建导出脚本：

```bash
#!/bin/bash
# ~/.ai-shared/scripts/export-openclaw-memory.sh

SQLITE_DB="$HOME/.openclaw/memory/main.sqlite"
EXPORT_FILE="$HOME/.ai-shared/memory/openclaw-exported.md"

# 从 SQLite 导出记忆
sqlite3 "$SQLITE_DB" <<EOF
.mode markdown
.output $EXPORT_FILE
SELECT 
    '## ' || path || ' (chunk ' || id || ')' as header,
    text
FROM chunks
WHERE source = 'memory'
ORDER BY updated_at DESC
LIMIT 50;
.quit
EOF

echo "已导出 OpenClaw 记忆到 $EXPORT_FILE"
echo "请手动审查并合并到 MEMORY.md"
```

#### 方案 3: 使用 OpenClaw 的 REM 功能

OpenClaw 的 REM (Rapid Eye Movement) 功能可以生成结构化的记忆报告：

```bash
# 预览 REM 反思
openclaw memory rem-harness --json

# 将 REM 记忆写入 DREAMS.md
openclaw memory rem-backfill --path ~/.ai-shared/memory

# 可选：同时更新短期记忆存储
openclaw memory rem-backfill --path ~/.ai-shared/memory --stage-short-term
```

## 使用指南

### 初始设置

1. **创建统一目录**
```bash
mkdir -p ~/.ai-shared/memory
mkdir -p ~/.ai-shared/skills
```

2. **迁移现有记忆**
```bash
# 备份原有记忆
cp -r ~/.claude/projects/-Users-perryxu/memory ~/.claude/projects/-Users-perryxu/memory.backup

# 复制到统一位置
cp ~/.claude/projects/-Users-perryxu/memory/*.md ~/.ai-shared/memory/

# 创建符号链接
rm -rf ~/.claude/projects/-Users-perryxu/memory
ln -s ~/.ai-shared/memory ~/.claude/projects/-Users-perryxu/memory

# OpenClaw 记忆链接
cd ~/.openclaw/memory
ln -s ~/.ai-shared/memory/*.md .
```

3. **迁移 Skills**
```bash
# 复制 skills 到统一位置
cp -r ~/.agents/skills/* ~/.ai-shared/skills/

# 创建符号链接
cd ~/.openclaw/skills
rm -rf *
ln -s ~/.ai-shared/skills/* .
```

4. **配置 OpenClaw memory**
```bash
# 编辑 ~/.openclaw/openclaw.json
# 设置 memorySearch.enabled = true
# 设置 memorySearch.provider = "ollama"
# 设置 memorySearch.model = "nomic-embed-text"

# 下载 embedding 模型
ollama pull nomic-embed-text

# 初始索引
openclaw memory index --force
```

### 日常使用

#### 添加新记忆

**方法 1: 直接编辑 Markdown（推荐）**
```bash
# 编辑记忆文件
vim ~/.ai-shared/memory/MEMORY.md

# 更新 OpenClaw 索引
openclaw memory index --force
```

**方法 2: 通过 Claude Code**
- 在对话中告诉 Claude Code 需要记住的内容
- Claude Code 会自动写入 MEMORY.md
- 然后运行 `openclaw memory index --force`

**方法 3: 通过 OpenClaw promote**
```bash
# 查看待提升的记忆
openclaw memory promote --limit 10

# 应用到 MEMORY.md
openclaw memory promote --apply
```

#### 搜索记忆

**Claude Code:**
- 记忆自动加载到每次对话的上下文中
- 直接询问即可

**OpenClaw:**
```bash
# 语义搜索
openclaw memory search "关键词"

# 限制结果数量
openclaw memory search --query "部署流程" --max-results 5
```

#### 检查同步状态

```bash
# 查看 OpenClaw 索引状态
openclaw memory status

# 检查文件修改时间
ls -lt ~/.ai-shared/memory/

# 验证符号链接
ls -la ~/.openclaw/memory/
ls -la ~/.claude/projects/-Users-perryxu/memory/
```

### 维护操作

#### 重建索引
```bash
# 强制重建 OpenClaw 索引
openclaw memory index --force

# 修复索引问题
openclaw memory status --fix
```

#### 清理过期记忆
```bash
# 手动编辑 MEMORY.md，删除不需要的内容
vim ~/.ai-shared/memory/MEMORY.md

# 重建索引
openclaw memory index --force
```

#### 备份记忆
```bash
# 备份整个 .ai-shared 目录
tar -czf ~/ai-shared-backup-$(date +%Y%m%d).tar.gz ~/.ai-shared/

# 或使用 Git 版本控制
cd ~/.ai-shared
git init
git add .
git commit -m "Backup AI memories and skills"
```

## 故障排查

### 问题 1: OpenClaw 索引失败

**症状：**
```
Memory index failed: embeddings failed
```

**解决：**
```bash
# 检查 ollama 服务
ollama list

# 确保 nomic-embed-text 已安装
ollama pull nomic-embed-text

# 检查 OpenClaw 配置
grep -A 5 "memorySearch" ~/.openclaw/openclaw.json

# 重启 OpenClaw gateway
openclaw gateway restart
```

### 问题 2: 符号链接失效

**症状：**
```
ls: cannot access '~/.openclaw/memory/MEMORY.md': No such file or directory
```

**解决：**
```bash
# 检查目标文件是否存在
ls -la ~/.ai-shared/memory/MEMORY.md

# 重新创建符号链接
cd ~/.openclaw/memory
rm MEMORY.md
ln -s ~/.ai-shared/memory/MEMORY.md .
```

### 问题 3: 记忆不同步

**症状：**
Claude Code 看到的记忆和 OpenClaw 搜索结果不一致

**解决：**
```bash
# 检查文件修改时间
stat ~/.ai-shared/memory/MEMORY.md

# 强制重建 OpenClaw 索引
openclaw memory index --force

# 验证索引状态
openclaw memory status
```

### 问题 4: 文件权限问题

**症状：**
```
Permission denied: ~/.ai-shared/memory/MEMORY.md
```

**解决：**
```bash
# 修复权限
chmod 644 ~/.ai-shared/memory/*.md
chmod 755 ~/.ai-shared/memory/

# 确保所有者正确
chown -R $USER:staff ~/.ai-shared/
```

## 最佳实践

### 1. 记忆组织

**MEMORY.md 结构建议：**
```markdown
# Claude Code Memory

## 用户信息
- 姓名、时区、偏好等

## 活跃项目
- 当前正在进行的项目

## 技术栈偏好
- 常用技术、框架、工具

## 工作流程
- 开发习惯、部署流程等

## 参考资料
- 重要文档、API 链接等
```

### 2. 定期维护

- **每周**：审查和清理过期记忆
- **每月**：运行 `openclaw memory promote` 提升重要记忆
- **每季度**：完整备份 `~/.ai-shared/` 目录

### 3. 版本控制

```bash
cd ~/.ai-shared
git init
git add .
git commit -m "Initial commit"

# 每次重要修改后提交
git add memory/MEMORY.md
git commit -m "Update: 添加新项目记忆"
```

### 4. 避免冲突

- 主要通过 Claude Code 编辑记忆
- OpenClaw 主要用于搜索和检索
- 使用 `openclaw memory promote` 时先预览再应用

## 技术细节

### OpenClaw Memory 架构

```
Markdown 文件
    ↓
  读取
    ↓
文本分块 (chunks)
    ↓
生成嵌入向量 (embeddings)
    ↓
存储到 SQLite
    ├── files 表：文件元数据
    ├── chunks 表：文本块 + 向量
    └── embedding_cache 表：嵌入缓存
```

### 向量搜索流程

```
用户查询
    ↓
生成查询向量
    ↓
SQLite 向量相似度搜索
    ↓
返回最相关的文本块
```

### 文件监控机制

可以使用 `fswatch` 或 `inotify` 实现实时监控：

```bash
# macOS
brew install fswatch

# 监控 memory 目录变化
fswatch -o ~/.ai-shared/memory | while read; do
    echo "检测到记忆文件变化，更新索引..."
    openclaw memory index --force
done
```

## 扩展功能

### 1. 跨设备同步

使用 Git + GitHub/GitLab：

```bash
cd ~/.ai-shared
git remote add origin git@github.com:username/ai-shared.git
git push -u origin main

# 在其他设备
git clone git@github.com:username/ai-shared.git ~/.ai-shared
```

### 2. 记忆分类

创建多个记忆文件：

```
~/.ai-shared/memory/
├── MEMORY.md           # 主记忆
├── projects.md         # 项目记忆
├── technical.md        # 技术记忆
├── personal.md         # 个人偏好
└── references.md       # 参考资料
```

### 3. 自动化工作流

创建 Git hooks：

```bash
# ~/.ai-shared/.git/hooks/post-commit
#!/bin/bash
echo "记忆已更新，同步到 OpenClaw..."
openclaw memory index --force
echo "同步完成"
```

## 参考资料

- [OpenClaw Memory 文档](https://docs.openclaw.ai/memory)
- [Claude Code Memory 系统](https://docs.anthropic.com/claude-code/memory)
- [SQLite FTS5 全文搜索](https://www.sqlite.org/fts5.html)
- [向量嵌入原理](https://platform.openai.com/docs/guides/embeddings)

## 更新日志

- **2026-04-21**: 初始版本，实现 Claude Code 和 OpenClaw 记忆统一管理
- 解决了 SQLite 到 Markdown 的同步问题
- 实现了读写冲突的多种解决方案
