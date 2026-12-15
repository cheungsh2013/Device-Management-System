# 設備管理系統

一個用於管理設備的 Flutter 應用程式。

## 功能特點

- 設備信息管理
- 設備狀態追蹤
- 設備分類管理
- 自定義表單配置
- 數據導出功能（Excel、PDF、HTML）
- 條碼掃描功能

## 技術棧

- Flutter 3.16.9
- Dart 3.2.6
- Firebase
- SQLite
- 其他依賴包見 pubspec.yaml

## 安裝說明

1. 克隆倉庫：
   ```bash
   git clone https://github.com/cheungsh2013/device-management-system.git
   ```

2. 安裝依賴：
   ```bash
   flutter pub get
   ```

3. 運行應用：
   ```bash
   flutter run
   ```

## 構建說明

應用程式會自動構建並發布到 GitHub Releases。你可以在 Releases 頁面下載最新的 APK。

## 測試說明

1. 下載最新版本的 APK
2. 在 Android 設備上安裝
3. 測試所有主要功能
4. 如發現問題，請在 Issues 中回報

## 貢獻指南

1. Fork 本倉庫
2. 創建你的特性分支 (`git checkout -b feature/AmazingFeature`)
3. 提交你的更改 (`git commit -m 'Add some AmazingFeature'`)
4. 推送到分支 (`git push origin feature/AmazingFeature`)
5. 開啟一個 Pull Request

## 授權

本專案採用 MIT 授權 - 詳見 [LICENSE](LICENSE) 文件

## 主要功能

- 設備添加、編輯和刪除
- 設備狀態追蹤
- 設備圖片上傳
- 設備信息導出（PDF、HTML、Excel）
- 設備信息導入（Excel）
- 設備搜索和篩選
- 設備分類管理

## 技術特點

- 使用 Flutter 框架開發
- 使用 SQLite 進行本地數據存儲
- 支持多平台（Android、iOS、Windows、macOS）
- 響應式設計，適配不同屏幕尺寸
- 支持離線使用

## 開發環境要求

- Flutter 3.19.0 或更高版本
- Dart 3.3.0 或更高版本
- Android Studio / VS Code
- Git

## 使用說明

1. 添加設備：點擊右下角的 "+" 按鈕
2. 編輯設備：在設備列表中點擊設備卡片
3. 刪除設備：在設備詳情頁面點擊刪除按鈕
4. 導出數據：在設備列表頁面點擊右上角的導出按鈕
5. 導入數據：在設備列表頁面點擊右上角的導入按鈕

## 聯繫方式

如有問題或建議，請通過GitHub Issue與我們聯繫。
