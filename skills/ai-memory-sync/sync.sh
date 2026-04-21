#!/bin/bash
# AI Memory Sync - 记忆同步脚本
# 用途：检测 Markdown 变化并自动更新 OpenClaw 索引
# 使用：bash sync.sh [--watch] [--export-openclaw]

MEMORY_DIR="$HOME/.ai-shared/memory"
OPENCLAW_MEMORY="$HOME/.openclaw/memory"
LAST_SYNC_FILE="$OPENCLAW_MEMORY/.last-sync"
LOCK_FILE="/tmp/ai-memory-sync.lock"
MODE=${1:-""}

# ── 文件锁：防止并发写入冲突 ─────────────────────────────────
acquire_lock() {
  exec 200>"$LOCK_FILE"
  if ! flock -w 10 200; then
    echo "错误：无法获取文件锁，另一个同步进程正在运行" >&2
    exit 1
  fi
}

release_lock() {
  flock -u 200
  rm -f "$LOCK_FILE"
}

# ── 检查是否需要同步 ─────────────────────────────────────────
needs_sync() {
  local latest_mtime
  latest_mtime=$(find "$MEMORY_DIR" -name "*.md" -type f -exec stat -f %m {} \; 2>/dev/null | sort -n | tail -1)
  [ -z "$latest_mtime" ] && return 1

  local last_sync=0
  [ -f "$LAST_SYNC_FILE" ] && last_sync=$(cat "$LAST_SYNC_FILE")

  [ "$latest_mtime" -gt "$last_sync" ]
}

# ── 执行同步 ─────────────────────────────────────────────────
do_sync() {
  echo "[$(date '+%H:%M:%S')] 检测到记忆文件更新，同步中..."

  acquire_lock

  # 确保 OpenClaw memory 目录中的符号链接是最新的
  for f in "$MEMORY_DIR"/*.md; do
    [ -f "$f" ] || continue
    fname=$(basename "$f")
    target="$OPENCLAW_MEMORY/$fname"
    if [ ! -e "$target" ] && [ ! -L "$target" ]; then
      ln -s "$f" "$target"
      echo "  新增链接: $fname"
    fi
  done

  # 更新 OpenClaw 索引
  if command -v openclaw &>/dev/null; then
    openclaw memory index --force 2>&1 | grep -v "fts unavailable" | grep -v "^$" || true
  fi

  # 记录同步时间
  date +%s > "$LAST_SYNC_FILE"

  release_lock
  echo "[$(date '+%H:%M:%S')] 同步完成"
}

# ── 从 OpenClaw 导出记忆到 Markdown ──────────────────────────
export_openclaw_memory() {
  local sqlite_db="$OPENCLAW_MEMORY/main.sqlite"
  local export_file="$MEMORY_DIR/openclaw-promoted.md"

  if [ ! -f "$sqlite_db" ]; then
    echo "错误：SQLite 数据库不存在: $sqlite_db" >&2
    return 1
  fi

  echo "从 OpenClaw SQLite 导出记忆..."

  # 检查是否有 promote 候选
  local count
  count=$(sqlite3 "$sqlite_db" "SELECT COUNT(*) FROM chunks WHERE source='memory';" 2>/dev/null || echo 0)
  echo "  当前索引: $count 个文本块"

  # 使用 openclaw promote 导出高分记忆
  if command -v openclaw &>/dev/null; then
    echo "  检查待提升的短期记忆..."
    openclaw memory promote --limit 20 --min-score 0.7 2>&1 | grep -v "fts unavailable" || true
    echo ""
    echo "  如需将记忆追加到 MEMORY.md，运行："
    echo "    openclaw memory promote --apply"
  fi
}

# ── 主逻辑 ───────────────────────────────────────────────────
case "$MODE" in
  --watch)
    echo "=== 记忆文件监控模式 ==="
    echo "监控目录: $MEMORY_DIR"
    echo "按 Ctrl+C 停止"
    echo ""

    if ! command -v fswatch &>/dev/null; then
      echo "提示：安装 fswatch 可获得更好的监控体验: brew install fswatch"
      echo "使用轮询模式（每 30 秒检查一次）..."
      while true; do
        needs_sync && do_sync
        sleep 30
      done
    else
      fswatch -o "$MEMORY_DIR" | while read; do
        needs_sync && do_sync
      done
    fi
    ;;

  --export-openclaw)
    export_openclaw_memory
    ;;

  --status)
    echo "=== 记忆同步状态 ==="
    echo ""
    echo "共享目录: $MEMORY_DIR"
    echo "文件列表:"
    ls -lh "$MEMORY_DIR"/*.md 2>/dev/null | awk '{print "  " $NF " (" $5 ")"}'
    echo ""
    echo "OpenClaw 符号链接:"
    ls -la "$OPENCLAW_MEMORY"/*.md 2>/dev/null | awk '{print "  " $0}'
    echo ""
    echo "Claude Code 符号链接:"
    ls -la "$HOME/.claude/projects/-Users-perryxu/memory" 2>/dev/null
    echo ""
    if command -v openclaw &>/dev/null; then
      echo "OpenClaw 索引状态:"
      openclaw memory status 2>&1 | grep -v "fts unavailable" | head -10
    fi
    ;;

  *)
    # 默认：单次同步
    if needs_sync; then
      do_sync
    else
      echo "[$(date '+%H:%M:%S')] 记忆文件无变化，无需同步"
    fi
    ;;
esac
