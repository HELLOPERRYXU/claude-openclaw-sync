# AI Memory Sync / AI 记忆同步

Unified memory & skills management for Claude Code and OpenClaw.  
Claude Code 与 OpenClaw 的统一记忆和技能管理工具。

## Overview / 概述

This skill unifies memory (markdown files) and skills management between Claude Code and OpenClaw, solving data sharing and synchronization issues.  
这个 skill 用于统一管理 Claude Code 和 OpenClaw 的记忆（memory）和技能（skills），解决两个 AI 系统的数据共享和同步问题。

## Problem / 问题背景

### Original State / 原始状态
- **Claude Code memory**: `~/.claude/projects/-Users-perryxu/memory/*.md` (Markdown format / Markdown 格式)
- **OpenClaw memory**: `~/.openclaw/memory/main.sqlite` (SQLite database / SQLite 数据库)
- **Skills**: Scattered across multiple directories / 分散在多个目录

### Core Challenges / 核心挑战

1. **Format Incompatibility / 格式不兼容**
   - Claude Code uses Markdown (human-readable) / Claude Code 使用 Markdown（人类可读）
   - OpenClaw uses SQLite + vector embeddings (semantic search) / OpenClaw 使用 SQLite + 向量嵌入（语义搜索）

2. **Data Duplication / 数据重复**
   - Each system maintains its own copy / 两个系统维护各自的副本
   - Skills stored in multiple locations / Skills 在多个位置重复存储

3. **Sync Difficulty / 同步困难**
   - Changes in one place don't auto-update the other / 修改一处，另一处不会自动更新
   - Easy to cause memory inconsistency / 容易导致记忆不一致

## Solution / 解决方案

### Architecture / 架构设计

```
~/.ai-shared/                    ← Unified storage / 统一存储中心
├── memory/                      ← Memory files (Markdown) / 记忆文件（Markdown 格式）
│   ├── MEMORY.md
│   └── *.md
└── skills/                      ← Skills directory / 技能目录
    └── ai-memory-sync/          ← This skill / 本 skill

Connected via symlinks / 通过符号链接连接到各系统：

Claude Code:
~/.claude/projects/-Users-perryxu/memory/ → ~/.ai-shared/memory/

OpenClaw:
~/.openclaw/memory/MEMORY.md → ~/.ai-shared/memory/MEMORY.md
~/.openclaw/skills/* → ~/.ai-shared/skills/*
```

### Key Technical Decisions / 关键技术决策

#### 1. Markdown as Single Source of Truth / Markdown 作为唯一真实数据源

**Why / 原因:**
- Human-readable and editable / 人类可读可编辑
- Git-friendly for version control / 版本控制友好（Git）
- Cross-system compatibility / 跨系统兼容性好
- Simple and reliable / 简单可靠

**Implementation / 实现:**
- All memories stored as Markdown in `~/.ai-shared/memory/` / 所有记忆以 Markdown 格式存储在 `~/.ai-shared/memory/`
- Claude Code reads Markdown directly / Claude Code 直接读取 Markdown
- OpenClaw indexes Markdown into SQLite (read-only index) / OpenClaw 将 Markdown 索引到 SQLite（只读索引）

#### 2. SQLite as Read-Only Index / SQLite 作为只读索引

**OpenClaw's SQLite database role / OpenClaw 的 SQLite 数据库定位:**
- **Not** a data source, but an index of Markdown / **不是**数据源，而是 Markdown 的索引
- Used for vector search and semantic retrieval / 用于向量搜索和语义检索
- Periodically rebuilt from Markdown / 定期从 Markdown 重建索引

**Sync strategy / 同步策略:**
```
Markdown (source of truth / 真实数据)
    ↓
  Index / 索引
    ↓
SQLite (read-only index / 只读索引)
```

#### 3. Symlinks for Sharing / 符号链接实现共享

**Advantages / 优势:**
- OS-level file sharing / 操作系统级别的文件共享
- Zero-latency sync / 零延迟同步
- No extra storage / 不占用额外存储空间
- Modify once, all links auto-update / 修改一处，所有链接自动生效

## Read/Write Conflict Resolution / 读写冲突解决方案

### Problem Analysis / 问题分析

Both systems might modify the same Markdown file simultaneously, causing:  
两个系统可能同时修改同一个 Markdown 文件，导致：
1. File corruption / 文件损坏
2. Data loss / 数据丢失
3. Index inconsistency / 索引不一致

### Solution Strategies / 解决策略

#### Strategy 1: Single-Writer Principle (Recommended) / 策略 1: 单向写入原则（推荐）

**Rules / 规则:**
- **Only Claude Code writes to Markdown files** / **只有 Claude Code 可以写入 Markdown 文件**
- OpenClaw only reads and indexes Markdown / OpenClaw 只读取和索引 Markdown
- OpenClaw's new memories written via Claude Code / OpenClaw 的新记忆通过 Claude Code 写入

**Workflow / 工作流程:**
1. User adds/modifies memory via Claude Code / 用户通过 Claude Code 添加/修改记忆
2. Claude Code writes to `~/.ai-shared/memory/MEMORY.md` / Claude Code 写入 `~/.ai-shared/memory/MEMORY.md`
3. Run `openclaw memory index --force` to update index / 运行 `openclaw memory index --force` 更新索引
4. OpenClaw can search latest memories / OpenClaw 可以搜索最新记忆

#### Strategy 2: File Lock Mechanism (Advanced) / 策略 2: 文件锁机制（高级）

If both systems need write access, use file locks:  
如果需要两个系统都能写入，使用文件锁：

```bash
#!/bin/bash
# Acquire lock before writing / 写入前获取锁
LOCKFILE="/tmp/ai-memory.lock"

exec 200>"$LOCKFILE"
flock -w 10 200 || exit 1

# Write operation / 写入操作
echo "New memory content" >> ~/.ai-shared/memory/MEMORY.md

# Release lock / 释放锁
flock -u 200
```

#### Strategy 3: Timestamp Detection (For Index Sync) / 策略 3: 时间戳检测（用于索引同步）

OpenClaw checks file modification time before indexing:  
OpenClaw 在索引前检查文件修改时间：

```bash
# Check if file was modified / 检查文件是否被修改
if [ ~/.ai-shared/memory/MEMORY.md -nt ~/.openclaw/memory/main.sqlite ]; then
    echo "Memory file updated, reindexing..." / "检测到记忆文件更新，重新索引..."
    openclaw memory index --force
fi
```

### Auto-Sync Script / 自动同步脚本

Monitor script that auto-detects Markdown changes and updates index:  
监控脚本，自动检测 Markdown 变化并更新索引：

See `sync.sh` for implementation details.  
详见 `sync.sh` 的实现。

## SQLite to Markdown Sync / SQLite 到 Markdown 的同步问题

### Problem / 问题描述

OpenClaw may generate new memories through:  
OpenClaw 可能通过以下功能生成新记忆：
- `openclaw memory promote` - Promote short-term to long-term memory / 提升短期记忆到长期记忆
- Dreaming feature - Auto-organize and refine memories / 自动整理和提炼记忆
- REM reflection - Generate deep memories / 生成深度记忆

These memories may only exist in SQLite and need to sync back to Markdown.  
这些记忆可能只存在于 SQLite 中，需要同步回 Markdown。

### Solutions / 解决方案

#### Solution 1: Configure OpenClaw to Write Directly to Markdown (Recommended) / 方案 1: 配置 OpenClaw 直接写入 Markdown（推荐）

OpenClaw's `memory promote` feature supports appending directly to MEMORY.md:  
OpenClaw 的 `memory promote` 功能支持直接追加到 MEMORY.md：

```bash
# View short-term memories to promote / 查看待提升的短期记忆
openclaw memory promote --limit 10 --min-score 0.75

# Append high-scoring memories to MEMORY.md / 将高分记忆追加到 MEMORY.md
openclaw memory promote --apply
```

**Configuration / 配置:**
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
              "mode": "both",  // Write to both SQLite and Markdown / 同时写入 SQLite 和 Markdown
              "separateReports": false
            }
          }
        }
      }
    }
  }
}
```

#### Solution 2: Periodic Export from SQLite to Markdown / 方案 2: 定期导出 SQLite 记忆到 Markdown

Create export script / 创建导出脚本:

```bash
#!/bin/bash
# Export OpenClaw memories / 导出 OpenClaw 记忆
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh --export-openclaw
```

#### Solution 3: Use OpenClaw's REM Feature / 方案 3: 使用 OpenClaw 的 REM 功能

OpenClaw's REM (Rapid Eye Movement) feature generates structured memory reports:  
OpenClaw 的 REM 功能可以生成结构化的记忆报告：

```bash
# Preview REM reflections / 预览 REM 反思
openclaw memory rem-harness --json

# Write REM memories to DREAMS.md / 将 REM 记忆写入 DREAMS.md
openclaw memory rem-backfill --path ~/.ai-shared/memory

# Optional: also update short-term memory store / 可选：同时更新短期记忆存储
openclaw memory rem-backfill --path ~/.ai-shared/memory --stage-short-term
```

## Usage Guide / 使用指南

### Initial Setup / 初始设置

1. **Create unified directory / 创建统一目录**
```bash
mkdir -p ~/.ai-shared/memory
mkdir -p ~/.ai-shared/skills
```

2. **Run setup script / 运行设置脚本**
```bash
bash ~/.ai-shared/skills/ai-memory-sync/setup.sh
```

This will:  
这将会：
- Migrate existing memories / 迁移现有记忆
- Create symlinks / 创建符号链接
- Configure OpenClaw memory plugin / 配置 OpenClaw memory 插件
- Download embedding model / 下载 embedding 模型
- Initialize index / 初始化索引

### Daily Usage / 日常使用

#### Add New Memory / 添加新记忆

**Method 1: Direct edit (Recommended) / 方法 1: 直接编辑（推荐）**
```bash
# Edit memory file / 编辑记忆文件
vim ~/.ai-shared/memory/MEMORY.md

# Update OpenClaw index / 更新 OpenClaw 索引
openclaw memory index --force
```

**Method 2: Via Claude Code / 方法 2: 通过 Claude Code**
- Tell Claude Code what to remember in conversation / 在对话中告诉 Claude Code 需要记住的内容
- Claude Code auto-writes to MEMORY.md / Claude Code 自动写入 MEMORY.md
- Then run `openclaw memory index --force` / 然后运行 `openclaw memory index --force`

**Method 3: Via OpenClaw promote / 方法 3: 通过 OpenClaw promote**
```bash
# View memories to promote / 查看待提升的记忆
openclaw memory promote --limit 10

# Apply to MEMORY.md / 应用到 MEMORY.md
openclaw memory promote --apply
```

#### Search Memory / 搜索记忆

**Claude Code:**
- Memories auto-loaded into every conversation / 记忆自动加载到每次对话的上下文中
- Just ask directly / 直接询问即可

**OpenClaw:**
```bash
# Semantic search / 语义搜索
openclaw memory search "keyword"

# Limit results / 限制结果数量
openclaw memory search --query "deployment process" --max-results 5
```

#### Check Sync Status / 检查同步状态

```bash
# View OpenClaw index status / 查看 OpenClaw 索引状态
openclaw memory status

# Check file modification time / 检查文件修改时间
ls -lt ~/.ai-shared/memory/

# Verify symlinks / 验证符号链接
ls -la ~/.openclaw/memory/
ls -la ~/.claude/projects/-Users-perryxu/memory/
```

### Maintenance / 维护操作

#### Rebuild Index / 重建索引
```bash
# Force rebuild OpenClaw index / 强制重建 OpenClaw 索引
openclaw memory index --force

# Fix index issues / 修复索引问题
openclaw memory status --fix
```

#### Clean Old Memories / 清理过期记忆
```bash
# Manually edit MEMORY.md, delete unwanted content / 手动编辑 MEMORY.md，删除不需要的内容
vim ~/.ai-shared/memory/MEMORY.md

# Rebuild index / 重建索引
openclaw memory index --force
```

#### Backup Memories / 备份记忆
```bash
# Backup entire .ai-shared directory / 备份整个 .ai-shared 目录
tar -czf ~/ai-shared-backup-$(date +%Y%m%d).tar.gz ~/.ai-shared/

# Or use Git version control / 或使用 Git 版本控制
cd ~/.ai-shared
git init
git add .
git commit -m "Backup AI memories and skills"
```

## Troubleshooting / 故障排查

### Issue 1: OpenClaw Index Fails / 问题 1: OpenClaw 索引失败

**Symptoms / 症状:**
```
Memory index failed: embeddings failed
```

**Solution / 解决:**
```bash
# Check ollama service / 检查 ollama 服务
ollama list

# Ensure nomic-embed-text is installed / 确保 nomic-embed-text 已安装
ollama pull nomic-embed-text

# Check OpenClaw config / 检查 OpenClaw 配置
grep -A 5 "memorySearch" ~/.openclaw/openclaw.json

# Restart OpenClaw gateway / 重启 OpenClaw gateway
openclaw gateway restart
```

### Issue 2: Symlink Broken / 问题 2: 符号链接失效

**Symptoms / 症状:**
```
ls: cannot access '~/.openclaw/memory/MEMORY.md': No such file or directory
```

**Solution / 解决:**
```bash
# Check if target file exists / 检查目标文件是否存在
ls -la ~/.ai-shared/memory/MEMORY.md

# Recreate symlink / 重新创建符号链接
cd ~/.openclaw/memory
rm MEMORY.md
ln -s ~/.ai-shared/memory/MEMORY.md .
```

### Issue 3: Memory Out of Sync / 问题 3: 记忆不同步

**Symptoms / 症状:**
Claude Code sees different memories than OpenClaw search results  
Claude Code 看到的记忆和 OpenClaw 搜索结果不一致

**Solution / 解决:**
```bash
# Check file modification time / 检查文件修改时间
stat ~/.ai-shared/memory/MEMORY.md

# Force rebuild OpenClaw index / 强制重建 OpenClaw 索引
openclaw memory index --force

# Verify index status / 验证索引状态
openclaw memory status
```

## Best Practices / 最佳实践

### 1. Memory Organization / 记忆组织

**MEMORY.md structure suggestion / MEMORY.md 结构建议:**
```markdown
# Claude Code Memory

## User Information / 用户信息
- Name, timezone, preferences / 姓名、时区、偏好等

## Active Projects / 活跃项目
- Current ongoing projects / 当前正在进行的项目

## Tech Stack Preferences / 技术栈偏好
- Common technologies, frameworks, tools / 常用技术、框架、工具

## Workflows / 工作流程
- Development habits, deployment processes / 开发习惯、部署流程等

## References / 参考资料
- Important docs, API links / 重要文档、API 链接等
```

### 2. Regular Maintenance / 定期维护

- **Weekly / 每周**: Review and clean old memories / 审查和清理过期记忆
- **Monthly / 每月**: Run `openclaw memory promote` to elevate important memories / 运行 `openclaw memory promote` 提升重要记忆
- **Quarterly / 每季度**: Full backup of `~/.ai-shared/` directory / 完整备份 `~/.ai-shared/` 目录

### 3. Version Control / 版本控制

```bash
cd ~/.ai-shared
git init
git add .
git commit -m "Initial commit"

# After important changes / 每次重要修改后提交
git add memory/MEMORY.md
git commit -m "Update: add new project memory"
```

### 4. Avoid Conflicts / 避免冲突

- Primarily edit memories via Claude Code / 主要通过 Claude Code 编辑记忆
- Use OpenClaw mainly for search and retrieval / OpenClaw 主要用于搜索和检索
- Preview before applying when using `openclaw memory promote` / 使用 `openclaw memory promote` 时先预览再应用

## Technical Details / 技术细节

### OpenClaw Memory Architecture / OpenClaw Memory 架构

```
Markdown files / Markdown 文件
    ↓
  Read / 读取
    ↓
Text chunking / 文本分块 (chunks)
    ↓
Generate embeddings / 生成嵌入向量 (embeddings)
    ↓
Store in SQLite / 存储到 SQLite
    ├── files table: file metadata / files 表：文件元数据
    ├── chunks table: text blocks + vectors / chunks 表：文本块 + 向量
    └── embedding_cache table: embedding cache / embedding_cache 表：嵌入缓存
```

### Vector Search Flow / 向量搜索流程

```
User query / 用户查询
    ↓
Generate query vector / 生成查询向量
    ↓
SQLite vector similarity search / SQLite 向量相似度搜索
    ↓
Return most relevant text blocks / 返回最相关的文本块
```

## References / 参考资料

- [OpenClaw Memory Documentation](https://docs.openclaw.ai/memory)
- [Claude Code Memory System](https://docs.anthropic.com/claude-code/memory)
- [SQLite FTS5 Full-Text Search](https://www.sqlite.org/fts5.html)
- [Vector Embeddings Explained](https://platform.openai.com/docs/guides/embeddings)

## Changelog / 更新日志

- **2026-04-21**: Initial release / 初始版本
  - Implemented unified memory & skills management / 实现统一记忆和技能管理
  - Solved SQLite to Markdown sync / 解决 SQLite 到 Markdown 的同步问题
  - Implemented multiple read/write conflict solutions / 实现多种读写冲突解决方案
