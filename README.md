# AI Tools Unified Management Directory / AI 工具统一管理目录

Unified storage for Claude Code and OpenClaw shared resources.  
用于统一管理 Claude Code 和 OpenClaw 的共享资源。

## Quick Start / 快速开始

**Initial Setup / 首次设置：**
```bash
bash ~/.ai-shared/skills/ai-memory-sync/setup.sh
```

**Daily Usage / 日常使用：**
```bash
# Edit memory / 编辑记忆
vim ~/.ai-shared/memory/MEMORY.md

# Sync to OpenClaw / 同步到 OpenClaw
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh

# Or view quick reference / 或查看快速参考
cat ~/.ai-shared/skills/ai-memory-sync/QUICKSTART.md
```

## Directory Structure / 目录结构

```
~/.ai-shared/
├── memory/                      # Shared memory files (Markdown) / 共享的记忆文件（Markdown）
│   ├── MEMORY.md
│   └── user_dev_preferences.md
└── skills/                      # Shared skills (plugins) / 共享的 skills（技能/插件）
    └── ai-memory-sync/          ← Memory sync tool (this skill) / 记忆同步工具（本 skill）
        ├── README.md            ← Complete documentation / 完整文档
        ├── QUICKSTART.md        ← Quick reference / 快速参考
        ├── setup.sh             ← Initialization script / 初始化脚本
        └── sync.sh              ← Sync script / 同步脚本
```

## Symlink Relationships / 符号链接关系

### Claude Code
- `~/.claude/projects/-Users-perryxu/memory/` → `~/.ai-shared/memory/`

### OpenClaw
- `~/.openclaw/memory/MEMORY.md` → `~/.ai-shared/memory/MEMORY.md`
- `~/.openclaw/memory/user_dev_preferences.md` → `~/.ai-shared/memory/user_dev_preferences.md`
- `~/.openclaw/skills/*` → `~/.ai-shared/skills/*`

## Memory System Overview / Memory 系统说明

### Claude Code Memory
- **Format / 格式**: Markdown files / Markdown 文件
- **Location / 位置**: `~/.ai-shared/memory/*.md`
- **Purpose / 用途**: Human-readable memory files, loaded directly into conversation context / 人类可读的记忆文件，直接加载到对话上下文

### OpenClaw Memory
- **Format / 格式**: SQLite database + vector embeddings / SQLite 数据库 + 向量嵌入
- **Location / 位置**: `~/.openclaw/memory/main.sqlite`
- **Index Source / 索引源**: `~/.ai-shared/memory/*.md` (via symlinks / 通过符号链接)
- **Purpose / 用途**: Semantic search and intelligent retrieval / 语义搜索和智能检索
- **Embedding Model / 嵌入模型**: ollama/nomic-embed-text

Both systems now share the same markdown memory files:  
两个系统现在共享同一份 markdown 记忆文件：
- Claude Code reads markdown files directly / Claude Code 直接读取 markdown 文件
- OpenClaw indexes markdown files into SQLite database for vector search / OpenClaw 将 markdown 文件索引到 SQLite 数据库，支持向量搜索

## Usage / 使用方法

### Add New Memory / 添加新记忆
Edit `~/.ai-shared/memory/MEMORY.md` directly or create new `.md` files, then run:  
直接编辑 `~/.ai-shared/memory/MEMORY.md` 或创建新的 `.md` 文件，然后运行：
```bash
openclaw memory index --force
```

### Search Memory / 搜索记忆
```bash
openclaw memory search "keyword"
openclaw memory search "关键词"
```

### Check Memory Status / 查看记忆状态
```bash
openclaw memory status
```

## Advantages / 优势

1. **Unified Management / 统一管理** - All AI tools share the same skills and memory / 所有 AI 工具共享同一份 skills 和记忆
2. **Avoid Duplication / 避免重复** - No need to maintain the same files in multiple locations / 不需要在多个位置维护相同的文件
3. **Synchronized Updates / 同步更新** - Modify once, all tools see the latest content / 修改一处，所有工具都能看到最新内容
4. **Intelligent Retrieval / 智能检索** - OpenClaw provides vector search capability / OpenClaw 提供向量搜索能力
5. **Easy Backup / 易于备份** - Just backup the `~/.ai-shared/` directory / 只需备份 `~/.ai-shared/` 目录

## Backup / 备份

Original files backed up to:  
原始文件已备份到：
- Claude Code memory: `~/.claude/projects/-Users-perryxu/memory.backup/`

## Important Notes / 注意事项

- Do not delete the `~/.ai-shared/` directory, or symlinks will break / 不要删除 `~/.ai-shared/` 目录，否则会导致符号链接失效
- When adding new skills, create them directly in `~/.ai-shared/skills/` / 添加新的 skill 时，直接在 `~/.ai-shared/skills/` 中创建
- After modifying memory files, run `openclaw memory index --force` to update the index / 修改记忆文件后，运行 `openclaw memory index --force` 更新索引
- OpenClaw memory search requires ollama service running (using nomic-embed-text model) / OpenClaw 的 memory search 需要 ollama 服务运行（使用 nomic-embed-text 模型）

## Core Technical Solutions / 核心技术方案

### Read/Write Conflict Resolution / 读写冲突解决

**Single-Writer Principle (Recommended) / 采用单向写入原则（推荐）：**
- **Claude Code** writes to Markdown files / 负责写入 Markdown 文件
- **OpenClaw** only reads and indexes Markdown / 只读取和索引 Markdown
- Avoids both systems writing to the same file simultaneously / 避免两个系统同时写入同一文件

**File Lock Mechanism (implemented in sync.sh) / 文件锁机制（sync.sh 已实现）：**
- Uses `flock` to acquire file lock before writing / 使用 `flock` 在写入前获取文件锁
- Prevents concurrent write conflicts / 防止并发写入冲突
- Automatic timeout and error handling / 自动超时和错误处理

**Timestamp Detection (implemented in sync.sh) / 时间戳检测（sync.sh 已实现）：**
- Checks file modification time / 检查文件修改时间
- Only triggers sync when changes detected / 只在有变化时触发同步
- Avoids unnecessary index rebuilds / 避免不必要的索引重建

### SQLite to Markdown Sync / SQLite 到 Markdown 同步

**Problem / 问题:** OpenClaw may generate new memories through promote, dreaming, etc., which only exist in SQLite.  
OpenClaw 可能通过 promote、dreaming 等功能生成新记忆，只存在于 SQLite 中。

**Solutions / 解决方案:**

1. **Use OpenClaw promote feature (Recommended) / 使用 OpenClaw promote 功能（推荐）**
   ```bash
   openclaw memory promote --apply
   ```
   Directly appends high-scoring short-term memories to MEMORY.md  
   直接将高分短期记忆追加到 MEMORY.md

2. **Configure dreaming write mode / 配置 dreaming 写入模式**
   ```json
   {
     "plugins": {
       "entries": {
         "memory-core": {
           "config": {
             "dreaming": {
               "storage": {
                 "mode": "both"  // Write to both SQLite and Markdown / 同时写入 SQLite 和 Markdown
               }
             }
           }
         }
       }
     }
   }
   ```

3. **Periodic export check / 定期导出检查**
   ```bash
   bash ~/.ai-shared/skills/ai-memory-sync/sync.sh --export-openclaw
   ```

For detailed instructions, see: `~/.ai-shared/skills/ai-memory-sync/README.md`  
详细说明请查看：`~/.ai-shared/skills/ai-memory-sync/README.md`

## Related Documentation / 相关文档

- **Complete Documentation / 完整文档**: `~/.ai-shared/skills/ai-memory-sync/README.md`
- **Quick Reference / 快速参考**: `~/.ai-shared/skills/ai-memory-sync/QUICKSTART.md`
- **Initialization Script / 初始化脚本**: `~/.ai-shared/skills/ai-memory-sync/setup.sh`
- **Sync Script / 同步脚本**: `~/.ai-shared/skills/ai-memory-sync/sync.sh`
