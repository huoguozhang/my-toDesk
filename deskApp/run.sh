#!/bin/bash

# my-toDesk deskApp 构建脚本
# 用法:
#   ./run.sh          交互式选择环境和操作
#   ./run.sh dev      开发环境运行
#   ./run.sh prod     生产环境运行
#   ./run.sh build dev    开发环境打包
#   ./run.sh build prod   生产环境打包

cd "$(dirname "$0")"

ENV=""
ACTION=""

# 解析参数
if [ -n "$1" ]; then
  if [ "$1" = "build" ]; then
    ACTION="build"
    ENV="$2"
  else
    ACTION="run"
    ENV="$1"
  fi
fi

# 交互选择操作
if [ -z "$ACTION" ]; then
  echo "请选择操作:"
  echo "  1) run   - 运行调试"
  echo "  2) build - 打包构建"
  read -p "选择 [1]: " choice
  case "$choice" in
    2|build) ACTION="build" ;;
    *) ACTION="run" ;;
  esac
fi

# 交互选择环境
if [ -z "$ENV" ]; then
  echo ""
  echo "请选择环境:"
  echo "  1) dev  - 开发环境 (http://127.0.0.1:8066)"
  echo "  2) prod - 生产环境 (https://api.my-todesk.com)"
  read -p "选择 [1]: " choice
  case "$choice" in
    2|prod) ENV="prod" ;;
    *) ENV="dev" ;;
  esac
fi

echo ""
echo "=> 操作: $ACTION | 环境: $ENV"
echo ""

if [ "$ACTION" = "run" ]; then
  flutter run --dart-define=ENV="$ENV"
else
  flutter build macos --dart-define=ENV="$ENV"
fi
