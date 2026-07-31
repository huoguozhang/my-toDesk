# Flutter 命令速查（my-toDesk）

> 给自己看的备忘。Flutter 入门，命令旁边有通俗说明。
> 当前环境：Intel Mac (x86_64)，Flutter 3.35.4 / Dart 3.9.2，装在 `~/development/flutter`。

## 一、安装 / 重装 Flutter

Flutter 没有安装程序，本质就是**下载一个 zip 解压 + 配 PATH**。

```bash
# 1. 下载 zip（用迅雷/aria2 多线程更快，见下方"下载地址"）
# 2. 解压到 ~/development（会生成 flutter 目录）
mkdir -p ~/development
unzip -q ~/Desktop/work/my-toDesk/flutter_macos_3.35.4-stable.zip -d ~/development

# 3. 配 PATH（已写在 ~/.zshrc，新装才需要）
echo 'export PATH="$HOME/development/flutter/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc

# 4. 验证
flutter --version
```

> 类比 node：Flutter zip ≈ 绿色版 node 压缩包，解压即用；配 PATH ≈ 让终端能全局找到 `flutter` 命令（类似把 node 加进环境变量）。

### 下载地址（国内可用镜像，Intel x64）
```
# 华为云（快）
https://mirrors.huaweicloud.com/flutter/flutter_infra_release/releases/stable/macos/flutter_macos_3.35.4-stable.zip
# 中科大（备用）
https://mirrors.ustc.edu.cn/flutter/flutter_infra_release/releases/stable/macos/flutter_macos_3.35.4-stable.zip
```
- ❌ 不可用：清华（flutter 镜像已下线）、官方 storage.flutter-io.cn（已挂）
- 多线程下载：`aria2c -x16 -s16 -c -d ~/Downloads -o flutter.zip "上面的URL"`

### 校验 zip 是否下完整
```bash
stat -f%z 文件.zip        # 字节数，3.35.4 应为 1327597656
unzip -t 文件.zip         # 输出 "No errors detected" 即完整
```

## 二、镜像配置（下载慢/卡住时切换）

Flutter 有两个下载源环境变量，配在 `~/.zshrc`：

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn          # pub 包（flutter pub get 用）
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn  # 引擎/Dart SDK
```

> ⚠️ `storage.flutter-io.cn` **目前已挂**。如果 `flutter pub get` 或首次运行卡在下载引擎，改成华为云：
```bash
# 编辑 ~/.zshrc，把 FLUTTER_STORAGE_BASE_URL 改成：
export FLUTTER_STORAGE_BASE_URL=https://mirrors.huaweicloud.com/flutter
source ~/.zshrc
```
- 整包 zip 已自带 Dart SDK 和引擎，**首次 `flutter --version` 不联网**；联网主要发生在 `flutter pub get`（拉第三方库）。

## 三、日常开发命令

| 命令 | 作用（通俗说明） |
|------|------|
| `flutter --version` | 看版本 |
| `flutter doctor` | 体检：检查 Xcode、依赖、许可等是否齐全（类似 `npm doctor`） |
| `flutter doctor -v` | 体检详细版，排查问题用 |
| `flutter devices` | 列出可运行的设备（macOS/模拟器/真机） |
| `flutter pub get` | 装依赖（≈ `pnpm install`，读 pubspec.yaml） |
| `flutter pub add 包名` | 加依赖（≈ `pnpm add`） |
| `flutter run -d macos` | 在 macOS 桌面跑 App（本项目 deskApp 用这个） |
| `flutter run -d chrome` | 在浏览器跑（Web） |
| `flutter clean` | 清缓存/构建产物（构建出问题先试它，≈ 删 node_modules 重装） |
| `flutter build macos` | 打 macOS 发布包 |
| `dart analyze` | 静态检查代码（≈ eslint / tsc） |

### 运行中的热键（`flutter run` 后在终端按）
- `r` → 热重载（Hot Reload，改代码秒生效，≈ 前端 HMR）
- `R` → 热重启（Hot Restart，状态清空重来）
- `q` → 退出

## 四、本项目 deskApp（macOS 桌面端）

```bash
cd ~/Desktop/work/my-toDesk/deskApp
flutter pub get          # 首次/换依赖后
flutter run -d macos     # 运行被控端 App
```
- `pubspec.yaml` = 依赖清单（≈ package.json）
- `lib/` = Dart 源码（≈ src/）
- `macos/` = macOS 原生壳（Swift，键鼠注入 CGEvent 在这）

## 五、常见问题速查

| 现象 | 处理 |
|------|------|
| `flutter: command not found` | PATH 没配好，`source ~/.zshrc` 或检查 `~/.zshrc` 里的 export |
| `pub get` 卡住/超时 | 换镜像（见第二节），或检查网络/代理 |
| 首次运行卡在下载引擎 | `FLUTTER_STORAGE_BASE_URL` 改华为云 |
| 构建报错莫名其妙 | `flutter clean` 再 `flutter pub get` |
| doctor 报 Xcode 问题 | 本机 Xcode 已装，按提示 `sudo xcodebuild -license accept` 等 |
