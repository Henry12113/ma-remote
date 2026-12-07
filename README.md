# MA Remote · V1 MVP

平板无线扩展控制台（暗黑拟物风）。V1 = 连接设置 + OSC/Telnet 双驱动 + 15 推子页面 + 心跳/断线重连。

## 一、环境配置（一次性）
1. 安装 Flutter SDK（3.19+），加入 PATH；运行 `flutter doctor` 确认无红叉。
2. IDE 安装 Flutter / Dart 插件（Android Studio 或 VS Code）。
3. Android：安装 Android Studio + SDK；iOS：macOS + Xcode + CocoaPods。
4. 生成平台目录（本项目暂只含 lib/）：
   ```
   cd ma_remote
   flutter create --platforms=android,ios .
   flutter pub get
   ```
   > 注意：`flutter create` 不会覆盖已有的 lib/ 与 pubspec.yaml。

## 二、运行
```
flutter run
```
平板与电脑/控台必须在**同一 Wi-Fi 局域网**。iPad 真机运行需在 Xcode 里配置开发者签名。

## 三、连接设置
- grandMA3：选 OSC/UDP，填控台 IP，端口默认 **8000**（MA3 OSC 接收端口，按控台实际配置）。
- grandMA2：选 Telnet/TCP，端口默认 **30000**。
- 界面右上角圆点：绿色=在线，红色闪烁=断线（每 3 秒自动重连）。

## 四、V1 指令映射（可在 connection_controller.dart 修改）
| 操作 | MA3 (OSC) | MA2 (Telnet) |
|---|---|---|
| 推子 i (0-14) | `/PageN/Fader(201+i),i,值` | `executor (i+1) at 值` |
| Grand Master | `/PageN/Fader300,i,值` | `master at 值` |
| Go+/Go-/Pause | `/cmd,s,Go+ Exec N` | `Go+ Exec N` |

## 五、打包
- Android APK：`flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`，可直接安装。
- iOS IPA：需 Apple 开发者证书 / TestFlight，`flutter build ipa`（macOS 专属）。
- 常见报错：`cmdline-tools not found` → 装 Android SDK Command-line Tools；`CocoaPods not installed` → `sudo gem install cocoapods`；Gradle 失败 → `flutter clean` 后重编。

## 六、没有 MA 设备？用虚拟控台验证（推荐）
本机装了 Python 3 就能测，不需要真实控台：
1. 电脑上启动虚拟控台：
   ```
   cd ma_remote/tools
   python mock_console.py
   ```
   屏幕会打印一行 `>>> 在 App 里填写控台 IP: 192.168.x.x`（就是这台电脑的局域网 IP）。
2. 平板和电脑连**同一个 Wi-Fi**，App 里填这个 IP：
   - 测 MA3：选 OSC，端口 `8000`
   - 测 MA2：选 Telnet，端口 `30000`
3. 点连接 → 右上角圆点变绿；拖动推子时，电脑终端会实时打印 `[OSC <-] /Page1/Fader201 [100]` 等指令，并把值回传给 App（验证双向同步）。
4. 断开虚拟控台（Ctrl+C），App 红点闪烁并每 3 秒自动重连——验证容错逻辑。

> 这样能验证：连接握手、指令发送是否正确、Feedback 同步、心跳、断线报警与自动重连。唯一验证不了的是真实控台的"物理响应"，那部分等你有设备时再接。

**自动验证（我已在开发机跑通）**：`cd tools && python selftest.py`
该脚本会自动启动虚拟控台并模拟 App 客户端，实测 **8/8 项通过**：MA3 三条推子/按键回传、/cmd 命令行、MA2 握手、两条 Telnet 命令、断线检测。你本机构建 App 后按上面步骤连虚拟控台，即可验证 Flutter 端。

## 七、后续版本（未实现）
- V2：Encoders 1/2、Command Keys、拟物组件库、Haptic、OSC Feedback 双向同步、命令历史。
- V3：Layout 页、Web Remote（WebView）、局域网扫描、鸿蒙适配说明。
