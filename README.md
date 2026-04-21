# AI 工具统一管理目录

这个目录用于统一管理 Claude Code 和 OpenClaw 的共享资源。

## 快速开始

**首次设置：**
```bash
bash ~/.ai-shared/skills/ai-memory-sync/setup.sh
```

**日常使用：**
```bash
# 编辑记忆
vim ~/.ai-shared/memory/MEMORY.md

# 同步到 OpenClaw
bash ~/.ai-shared/skills/ai-memory-sync/sync.sh

# 或查看快速参考
cat ~/.ai-shared/skills/ai-memory-sync/QUICKSTART.md
```

## 目录结构

```
~/.ai-shared/
├── memory/          # 共享的记忆文件（Markdown）
│   ├── MEMORY.md
│   └── user_dev_preferences.md
└── skills/          # 共享的 skills（技能/插件）
    ├── ai-memory-sync/      ← 记忆同步工具（本 skill）
    │   ├── README.md        ← 完整文档
    │   ├── QUICKSTART.md    ← 快速参考
    │   ├── setup.sh         ← 初始化脚本
    │   └── sync.sh          ← 同步脚本
    ├── find-skills/
    ├── frontend-slides/
    ├── pptx/
    └── xiaohongshu-ops/
```

## 符号链接关系

### Claude Code
- `~/.claude/projects/-Users-perryxu/memory/` → `~/.ai-shared/memory/`

### OpenClaw
- `~/.openclaw/skills/find-skills` → `~/.ai-shared/skills/find-skills`
- `~/.openclaw/skills/frontend-slides` → `~/.ai-shared/skills/frontend-slides`
- `~/.openclaw/skills/pptx` → `~/.ai-shared/skills/pptx`
- `~/.openclaw/skills/xiaohongshu-ops` → `~/.ai-shared/skills/xiaohongshu-ops`
- `~/.openclaw/memory/MEMORY.md` → `~/.ai-shared/memory/MEMORY.md`
- `~/.openclaw/memory/user_dev_preferences.md` → `~/.ai-shared/memory/user_dev_preferences.md`

## Memory 系统说明

### Claude Code Memory
- 格式：Markdown 文件
- 位置：`~/.ai-shared/memory/*.md`
- 用途：人类可读的记忆文件，直接加载到对话上下文

### OpenClaw Memory
- 格式：SQLite 数据库 + 向量嵌入
- 位置：`~/.openclaw/memory/main.sqlite`
- 索引源：`~/.ai-shared/memory/*.md`（通过符号链接）
- 用途：语义搜索和智能检索
- Embedding 模型：ollama/nomic-embed-text

两个系统现在共享同一份 markdown 记忆文件：
- Claude Code 直接读取 markdown 文件
- OpenClaw 将 markdown 文件索引到 SQLite 数据库，支持向量搜索

## 使用方法

### 添加新记忆
直接编辑 `~/.ai-shared/memory/MEMORY.md` 或创建新的 `.md` 文件，然后运行：
```bash
openclaw memory index --force
```

### 搜索记忆
```bash
openclaw memory search "关键词"
```

### 查看记忆状态
```bash
openclaw memory status
```

## 优势

1. **统一管理** - 所有 AI 工具共享同一份 skills 和记忆
2. **避免重复** - 不需要在多个位置维护相同的文件
3. **同步更新** - 修改一处，所有工具都能看到最新内容
4. **智能检索** - OpenClaw 提供向量搜索能力
5. **易于备份** - 只需备份 `~/.ai-shared/` 目录

## 备份

原始文件已备份到：
- Claude Code memory: `~/.claude/projects/-Users-perryxu/memory.backup/`

## 注意事项

- 不要删除 `~/.ai-shared/` 目录，否则会导致符号链接失效
- 添加新的 skill 时，直接在 `~/.ai-shared/skills/` 中创建
- 修改记忆文件后，运行 `openclaw memory index --force` 更新索引
- OpenClaw 的 memory search 需要 ollama 服务运行（使用 nomic-embed-text 模型）

## 核心技术方案

### 读写冲突解决

**采用单向写入原则（推荐）：**
- **Claude Code** 负责写入 Markdown 文件
- **OpenClaw** 只读取和索引 Markdown
- 避免两个系统同时写入同一文件

**文件锁机制（sync.sh 已实现）：**
- 使用 `flock` 在写入前获取文件锁
- 防止并发写入冲突
- 自动超时和错误处理

**时间戳检测（sync.sh 已实现）：**
- 检查文件修改时间
- 只在有变化时触发同步
- 避免不必要的索引重建

### SQLite 到 Markdown 同步

**问题：** OpenClaw 可能通过 promote、dreaming 等功能生成新记忆，只存在于 SQLite 中。

**解决方案：**

1. **使用 OpenClaw promote 功能（推荐）**
   ```bash
   openclaw memory promote --apply
   ```
   直接将高分短期记忆追加到 MEMORY.md

2. **配置 dreaming 写入模式**
   ```json
   {
     "plugins": {
       "entries": {
         "memory-core": {
           "config": {
             "dreaming": {
               "storage": {
                 "mode": "both"  // 同时写入 SQLite 和 Markdown
               }
             }
           }
         }
       }
     }
   }
   ```

3. **定期导出检查**
   ```bash
   bash ~/.ai-shared/skills/ai-memory-sync/sync.sh --export-openclaw
   ```

详细说明请查看：`~/.ai-shared/skills/ai-memory-sync/README.md`

## 相关文档

- **完整文档**: `~/.ai-shared/skills/ai-memory-sync/README.md`
- **快速参考**: `~/.ai-shared/skills/ai-memory-sync/QUICKSTART.md`
- **初始化脚本**: `~/.ai-shared/skills/ai-memory-sync/setup.sh`
- **同步脚本**: `~/.ai-shared/skills/ai-memory-sync/sync.sh`
