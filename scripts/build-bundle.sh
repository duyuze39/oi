#!/usr/bin/env bash
set -euo pipefail

# 将 bin/oi、hosts/ 各宿主模板与 scripts/install.sh
# 打包成单文件可移植部署脚本 dist/deploy-oi.sh（无双份维护分叉）

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

OI_SRC="$ROOT_DIR/bin/oi"
SKILL_GROK_SRC="$ROOT_DIR/hosts/grok-bot/skills/oi/SKILL.md"
ADMIN_GROK_SRC="$ROOT_DIR/hosts/grok-bot/skills/oi/ADMIN.md"
SKILL_AGY_SRC="$ROOT_DIR/hosts/antigravity/skills/oi/SKILL.md"
ADMIN_AGY_SRC="$ROOT_DIR/hosts/antigravity/skills/oi/ADMIN.md"
AGY_AGENT_SRC="$ROOT_DIR/hosts/antigravity/agents/oi/agent.md"
SKILL_GENERIC_SRC="$ROOT_DIR/hosts/generic/skills/oi/SKILL.md"
ADMIN_GENERIC_SRC="$ROOT_DIR/hosts/generic/skills/oi/ADMIN.md"
INSTALL_SRC="$ROOT_DIR/scripts/install.sh"

DIST_DIR="$ROOT_DIR/dist"
OUT_FILE="$DIST_DIR/deploy-oi.sh"

EOF_BIN="__OI_BIN_EOF_2026__"
EOF_SKILL_GROK="__OI_SKILL_GROK_EOF_2026__"
EOF_ADMIN_GROK="__OI_ADMIN_GROK_EOF_2026__"
EOF_SKILL_AGY="__OI_SKILL_AGY_EOF_2026__"
EOF_ADMIN_AGY="__OI_ADMIN_AGY_EOF_2026__"
EOF_AGY_AGENT="__OI_AGY_AGENT_EOF_2026__"
EOF_SKILL_GENERIC="__OI_SKILL_GENERIC_EOF_2026__"
EOF_ADMIN_GENERIC="__OI_ADMIN_GENERIC_EOF_2026__"
EOF_INSTALL="__OI_INSTALL_EOF_2026__"

FILES_AND_MARKERS=(
  "$OI_SRC:$EOF_BIN:bin/oi"
  "$SKILL_GROK_SRC:$EOF_SKILL_GROK:hosts/grok-bot/skills/oi/SKILL.md"
  "$ADMIN_GROK_SRC:$EOF_ADMIN_GROK:hosts/grok-bot/skills/oi/ADMIN.md"
  "$SKILL_AGY_SRC:$EOF_SKILL_AGY:hosts/antigravity/skills/oi/SKILL.md"
  "$ADMIN_AGY_SRC:$EOF_ADMIN_AGY:hosts/antigravity/skills/oi/ADMIN.md"
  "$AGY_AGENT_SRC:$EOF_AGY_AGENT:hosts/antigravity/agents/oi/agent.md"
  "$SKILL_GENERIC_SRC:$EOF_SKILL_GENERIC:hosts/generic/skills/oi/SKILL.md"
  "$ADMIN_GENERIC_SRC:$EOF_ADMIN_GENERIC:hosts/generic/skills/oi/ADMIN.md"
  "$INSTALL_SRC:$EOF_INSTALL:scripts/install.sh"
)

for entry in "${FILES_AND_MARKERS[@]}"; do
  IFS=':' read -r file_path marker _rel <<< "$entry"
  if [[ ! -f "$file_path" ]]; then
    echo "错误: 缺少打包源文件 $file_path" >&2
    exit 1
  fi
  if grep -Fq "$marker" "$file_path"; then
    echo "错误: 源文件 $file_path 意外包含边界标记 $marker" >&2
    exit 1
  fi
done

mkdir -p "$DIST_DIR"
TMP_OUT="$(mktemp "$DIST_DIR/.deploy-oi.sh.XXXXXX")"
trap 'rm -f "$TMP_OUT"' EXIT

{
  cat <<'HEADER'
#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Oi (Outsourcing Intelligence，外包智能) 全自包含单文件部署包
# 支持 18 种全球及中文区主流厂商预设、4 类宿主开箱适配与可选 Antigravity 子智能体挂载
# 由 scripts/build-bundle.sh 自动生成，请勿直接手工修改生成产物。
# ==============================================================================

TMP_BUNDLE_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "$TMP_BUNDLE_DIR"
}
trap cleanup EXIT

mkdir -p \
  "$TMP_BUNDLE_DIR/bin" \
  "$TMP_BUNDLE_DIR/hosts/grok-bot/skills/oi" \
  "$TMP_BUNDLE_DIR/hosts/antigravity/skills/oi" \
  "$TMP_BUNDLE_DIR/hosts/antigravity/agents/oi" \
  "$TMP_BUNDLE_DIR/hosts/generic/skills/oi" \
  "$TMP_BUNDLE_DIR/scripts"

HEADER

  for entry in "${FILES_AND_MARKERS[@]}"; do
    IFS=':' read -r file_path marker rel_path <<< "$entry"
    printf "cat <<'%s' > \"\$TMP_BUNDLE_DIR/%s\"\n" "$marker" "$rel_path"
    cat "$file_path"
    if [[ -s "$file_path" && "$(tail -c 1 "$file_path" | wc -l)" -eq 0 ]]; then
      printf '\n'
    fi
    printf "%s\n\n" "$marker"
  done

  cat <<'FOOTER'
chmod 755 "$TMP_BUNDLE_DIR/bin/oi" "$TMP_BUNDLE_DIR/scripts/install.sh"
bash "$TMP_BUNDLE_DIR/scripts/install.sh" "$@"
FOOTER
} > "$TMP_OUT"

chmod 755 "$TMP_OUT"
mv "$TMP_OUT" "$OUT_FILE"
echo "已生成 Oi 单文件部署包: $OUT_FILE ($(wc -c < "$OUT_FILE" | tr -d ' ') bytes)"
