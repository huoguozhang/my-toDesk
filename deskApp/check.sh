#!/bin/bash
# 验收脚本：所有检查通过才算任务完成
# 用法：cd deskApp && bash check.sh

set -e

FLUTTER=/Users/zlj2026/development/flutter/bin/flutter

echo "=== [1/3] 单元测试 ==="
$FLUTTER test test/ --reporter=compact

echo "=== [2/3] Integration test（需要 macOS 设备）==="
$FLUTTER test integration_test/ -d macos --reporter=compact

echo "=== [3/3] Release build ==="
$FLUTTER build macos

echo ""
echo "✅ 所有检查通过，可以交付"
