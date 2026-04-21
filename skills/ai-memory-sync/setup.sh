#!/bin/bash
# AI Memory Sync - 初始化设置脚本
# 用途：统一管理 Claude Code 和 OpenClaw 的记忆和 skills
# 使用：bash setup.sh [--force]

set -e

SHARED_DIR="$HOME/.ai-shared"
MEMORY_DIR="$SHARED_DIR/memory"
SKILLS_DIR="$SHARED_DIR/skills"
OPENCLAW_MEMORY="$HOME/.openclaw/memory"
OPENCLAW_SKILLS="$HOME/.openclaw/skills"
CLAUDE_MEMORY="$HOME/.claude/projects/-Users-perryxu/memory"
AGENTS_SKILLS="$HOME/.agents/skills"
FORCE=${1:-""}

echo "=== AI Memory Sync 初始化 ==="
echo ""

# ── 1. 创建统一目录 ──────────────────────────────────────────
echo "[1/6] 创建统一目录..."
mkdir -p "$MEMORY_DIR"
mkdir -p "$SKILLS_DIR"
echo "  ✓ $SHARED_DIR"

# ── 2. 迁移 Claude Code memory ───────────────────────────────
echo "[2/6] 迁移 Claude Code memory..."
if [ -d "$CLAUDE_MEMORY" ] && [ ! -L "$CLAUDE_MEMORY" ]; then
  cp -n "$CLAUDE_MEMORY"/*.md "$MEMORY_DIR/" 2>/dev/null || true
  mv "$CLAUDE_MEMORY" "${CLAUDE_MEMORY}.backup"
  ln -s "$MEMORY_DIR" "$CLAUDE_MEMORY"
  echo "  ✓ 已迁移并创建符号链接（原目录备份至 ${CLAUDE_MEMORY}.backup）"
elif [ -L "$CLAUDE_MEMORY" ]; then
  echo "  ✓ 符号链接已存在，跳过"
else
  ln -s "$MEMORY_DIR" "$CLAUDE_MEMORY"
  echo "  ✓ 已创建符号链接"
fi

# ── 3. 迁移 OpenClaw memory 符号链接 ─────────────────────────
echo "[3/6] 配置 OpenClaw memory 符号链接..."
for f in "$MEMORY_DIR"/*.md; do
  [ -f "$f" ] || continue
  fname=$(basename "$f")
  target="$OPENCLAW_MEMORY/$fname"
  if [ ! -e "$target" ] && [ ! -L "$target" ]; then
    ln -s "$f" "$target"
    echo "  ✓ 链接 $fname"
  else
    echo "  - 已存在 $fname，跳过"
  fi
done

# ── 4. 迁移 Skills ───────────────────────────────────────────
echo "[4/6] 迁移 Skills..."
if [ -d "$AGENTS_SKILLS" ]; then
  for skill_dir in "$AGENTS_SKILLS"/*/; do
    skill_name=$(basename "$skill_dir")
    dest="$SKILLS_DIR/$skill_name"
    if [ ! -d "$dest" ]; then
      cp -r "$skill_dir" "$dest"
      echo "  ✓ 复制 $skill_name"
    else
      echo "  - 已存在 $skill_name，跳过"
    fi
  done
fi

# 重建 OpenClaw skills 符号链接
echo "  配置 OpenClaw skills 符号链接..."
for skill_dir in "$SKILLS_DIR"/*/; do
  skill_name=$(basename "$skill_dir")
  [ "$skill_name" = "ai-memory-sync" ] && continue
  target="$OPENCLAW_SKILLS/$skill_name"
  if [ ! -e "$target" ] && [ ! -L "$target" ]; then
    ln -s "$skill_dir" "$target"
    echo "  ✓ 链接 $skill_name"
  else
    echo "  - 已存在 $skill_name，跳过"
  fi
done

# ── 5. 配置 OpenClaw memory 插件 ─────────────────────────────
echo "[5/6] 配置 OpenClaw memory 插件..."
OPENCLAW_JSON="$HOME/.openclaw/openclaw.json"

# 检查 memory-core 是否已启用
if grep -q '"memory-core"' "$OPENCLAW_JSON" 2>/dev/null; then
  echo "  ✓ memory-core 已配置"
else
  echo "  ⚠ 请手动在 openclaw.json 中启用 memory-core 插件："
  echo '    plugins.slots.memory = "memory-core"'
  echo '    plugins.allow 中添加 "memory-core"'
  echo '    agents.defaults.memorySearch.enabled = true'
  echo '    agents.defaults.memorySearch.provider = "ollama"'
  echo '    agents.defaults.memorySearch.model = "nomic-embed-text"'
fi

# 检查 nomic-embed-text 模型
if ollama list 2>/dev/null | grep -q "nomic-embed-text"; then
  echo "  ✓ nomic-embed-text 模型已安装"
else
  echo "  正在下载 nomic-embed-text 模型..."
  ollama pull nomic-embed-text
  echo "  ✓ 模型下载完成"
fi

# ── 6. 初始化索引 ────────────────────────────────────────────
echo "[6/6] 初始化 OpenClaw 记忆索引..."
if command -v openclaw &>/dev/null; then
  openclaw memory index --force 2>&1 | grep -v "fts unavailable" || true
  echo "  ✓ 索引完成"
else
  echo "  ⚠ openclaw 命令不可用，请手动运行: openclaw memory index --force"
fi

echo ""
echo "=== 设置完成 ==="
echo ""
echo "目录结构："
echo "  $SHARED_DIR/"
echo "  ├── memory/   ← 统一记忆文件（Markdown）"
echo "  └── skills/   ← 统一 skills 目录"
echo ""
echo "符号链接："
echo "  Claude Code memory → $MEMORY_DIR"
echo "  OpenClaw memory/*.md → $MEMORY_DIR/*.md"
echo "  OpenClaw skills/* → $SKILLS_DIR/*"
echo ""
echo "后续操作："
echo "  编辑记忆：vim $MEMORY_DIR/MEMORY.md"
echo "  更新索引：openclaw memory index --force"
echo "  搜索记忆：openclaw memory search '关键词'"
