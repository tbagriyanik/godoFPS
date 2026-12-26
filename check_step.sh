failed=0
while IFS= read -r script; do
  if ! "$GODOT_BIN" --headless --path "$PROJECT_PATH" --check-only --script "res://${script#./}" >/tmp/check.log 2>&1 || grep -q "SCRIPT ERROR\|Parse Error" /tmp/check.log; then
    echo "::error file=${script}::GDScript derleme hatasi"
    cat /tmp/check.log
    failed=1
  fi
done < <(find scripts -name '*.gd' | sort)
test "$failed" -eq 0 || exit 1
echo "GDScript static check passed"
