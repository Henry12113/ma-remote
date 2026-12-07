#!/usr/bin/env python3
"""
安卓一键构建（在你装了 Flutter 的电脑上运行）
作用：
  1) 检查 Flutter 环境
  2) 用 flutter create 补齐标准 Gradle 脚手架（不会删除已有 lib/ 和定制文件）
  3) 重新写入本项目的定制文件（INTERNET/VIBRATE 权限 + 横屏 + 包名）
  4) 构建可安装的 Release APK（未配签名时用 debug 签名，可正常安装测试）

运行： python build_android.py
"""
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # ma_remote/
ANDROID = os.path.join(ROOT, "android")

MANIFEST = '''<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.VIBRATE" />
    <uses-permission android:name="android.permission.WAKE_LOCK" />
    <application
        android:label="MA Remote"
        android:name="${applicationName}"
        android:icon="@mipmap/ic_launcher">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:launchMode="singleTop"
            android:taskAffinity=""
            android:theme="@style/LaunchTheme"
            android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
            android:hardwareAccelerated="true"
            android:windowSoftInputMode="adjustResize"
            android:screenOrientation="landscape">
            <meta-data android:name="io.flutter.embedding.android.NormalTheme" android:resource="@style/NormalTheme" />
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
        <meta-data android:name="flutterEmbedding" android:value="2" />
    </application>
</manifest>
'''

MAIN_ACTIVITY = '''package com.example.ma_remote

import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity()
'''

GRADLE_PROPS = '''org.gradle.jvmargs=-Xmx4G -XX:MaxMetaspaceSize=2G
android.useAndroidX=true
android.enableJetifier=true
'''


def write(path, content):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(content)
    print(f"  [写入] {os.path.relpath(path, ROOT)}")


def main():
    if shutil.which("flutter") is None:
        print("未找到 flutter 命令。请先安装 Flutter SDK 并加入 PATH。")
        print("安装指引见 README.md 第一节。")
        sys.exit(1)

    print("=" * 56)
    print(" MA Remote 安卓一键构建")
    print("=" * 56)

    # 1) 补齐标准脚手架（已存在文件不会被覆盖）
    print("[1/4] 补齐 Android Gradle 脚手架…")
    subprocess.run(
        ["flutter", "create", "--platforms=android", "--org", "com.example", "--project-name", "ma_remote", "."],
        cwd=ROOT, check=True,
    )

    # 2) 注入定制文件（保证权限/横屏/包名不被模板默认覆盖）
    print("[2/4] 注入定制权限与横屏配置…")
    write(os.path.join(ANDROID, "app", "src", "main", "AndroidManifest.xml"), MANIFEST)
    write(os.path.join(ANDROID, "app", "src", "main", "kotlin", "com", "example", "ma_remote", "MainActivity.kt"), MAIN_ACTIVITY)
    write(os.path.join(ANDROID, "gradle.properties"), GRADLE_PROPS)

    # 3) 拉依赖
    print("[3/4] 拉取依赖 flutter pub get…")
    subprocess.run(["flutter", "pub", "get"], cwd=ROOT, check=True)

    # 4) 构建 Release APK
    print("[4/4] 构建 Release APK…")
    subprocess.run(["flutter", "build", "apk", "--release"], cwd=ROOT, check=True)

    apk = os.path.join(ROOT, "build", "app", "outputs", "flutter-apk", "app-release.apk")
    print("=" * 56)
    if os.path.exists(apk):
        print(f" 构建成功！APK: {apk}")
        print(" 传到安卓平板安装即可：adb install <apk路径> 或直接用 U 盘/微信传过去点安装。")
    else:
        print(" 构建结束但未找到 APK，请把上面的报错发给 AI。")
    print("=" * 56)


if __name__ == "__main__":
    main()
