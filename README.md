# Image to Vector

PNG などのラスター画像を **SVG ベクター画像** に変換する、Flutter 製のデスクトップアプリです（macOS / Windows 対応）。

線画・ロゴ向けの「線画モード」と、写真・イラスト向けの「カラーモード」の両方に対応し、変換結果をリアルタイムでプレビューしながらパラメータを調整できます。

## ダウンロード（ビルド済み実行ファイル）

最新版は [Releases](https://github.com/poropi/imagetovector/releases) からダウンロードできます。

- **macOS**: `imagetovector-macos.zip` を解凍し `imagetovector.app` を実行
  - 署名なしのため、初回は `imagetovector.app` を右クリック →「開く」で起動してください。
    （またはターミナルで `xattr -dr com.apple.quarantine imagetovector.app`）
- **Windows**: `imagetovector-windows.zip` を解凍し `imagetovector.exe` を実行
  - 同梱の DLL と `data/` フォルダは `imagetovector.exe` と同じ場所に置いたままにしてください。

リリースは GitHub Actions（[.github/workflows/release.yml](.github/workflows/release.yml)）が
`v*` タグの push を契機に macOS / Windows 両方をビルドして自動生成します。

## 主な機能

- **2 つの変換モード**
  - **線画モード**: しきい値で 2 値化し、輪郭をトレース（ロゴ・アイコン向け）
  - **カラーモード**: median-cut で減色し、色領域ごとにトレース（写真・イラスト向け）
- **リアルタイムプレビュー**: パラメータ変更が即座に結果へ反映（縮小画像で高速表示、保存時はフル解像度）
- **調整パラメータ**: モード / 色数 / しきい値 / なめらかさ / 最小領域サイズ
- **ドラッグ & ドロップ**: ウィンドウに画像をドロップして読み込み
- **ファイル操作**: 画像を開く / SVG を任意の場所へ保存
- **SVG 出力**: 業界標準のベクター形式で書き出し

## 動作環境

| 項目 | バージョン |
|---|---|
| Flutter | 3.41.9 (stable) |
| Dart | 3.11.5 |
| 対象 OS | macOS / Windows（デスクトップ） |

## アーキテクチャ

ネイティブ依存ゼロの純 Dart 実装です。重い変換処理は `Isolate` 上で実行し、UI スレッドをブロックしません。

```
lib/
├── engine/              # 純Dartの変換エンジン（Flutter非依存・単体テスト可能）
│   ├── models.dart      #   コアデータ型（RasterImage / IndexedImage / ...）
│   ├── quantize.dart    #   減色（median-cut）/ 2値化（threshold）
│   ├── regions.dart     #   連結成分ラベリング（4近傍）
│   ├── contour.dart     #   輪郭追跡（セル境界のチェイン）
│   ├── simplify.dart    #   パス単純化（Douglas-Peucker）
│   ├── svg_builder.dart #   SVG文字列生成
│   ├── vectorizer.dart  #   変換パイプラインの統合
│   └── runner.dart      #   Isolateでの非同期実行
├── io/                  # 入出力
│   ├── image_loader.dart#   画像デコード・縮小（imageパッケージ）
│   └── file_io.dart     #   開く / 保存ダイアログ（file_selector）
├── state/
│   └── app_state.dart   # アプリ状態（debounce付き再生成・stale結果ガード）
├── ui/                  # 画面
│   ├── home_page.dart   #   ツールバー・D&D・レイアウト
│   ├── param_panel.dart #   モード切替・スライダー群
│   └── preview_pane.dart#   元画像 / ベクター結果のプレビュー
├── app.dart             # MaterialApp
└── main.dart            # エントリポイント
```

**変換パイプライン**: 減色/2値化 → 連結成分ラベリング → 輪郭追跡 → パス単純化 → SVG 生成

> なお v1 ではパスは多角形近似（直線）で出力し、「なめらかさ」は Douglas-Peucker の単純化強度に対応します。ベジェ曲線フィッティングは将来拡張です。

## セットアップ

[Flutter SDK](https://docs.flutter.dev/get-started/install)（3.41.9 以上）をインストール済みであることを前提とします。

```bash
# 依存パッケージの取得
flutter pub get
```

デスクトップサポートが未有効の場合は有効化してください:

```bash
flutter config --enable-macos-desktop --enable-windows-desktop
```

## 実行

開発用に起動する場合:

```bash
# macOS
flutter run -d macos

# Windows
flutter run -d windows
```

## ビルド（リリース）

```bash
# macOS — build/macos/Build/Products/Release/imagetovector.app が生成されます
flutter build macos

# Windows — build/windows/x64/runner/Release/ に生成されます
flutter build windows
```

## テスト

エンジン層を中心にユニットテスト、UI はスモークテストを用意しています。

```bash
flutter test
```

静的解析:

```bash
flutter analyze
```

## 使い方

1. アプリを起動する。
2. **「開く」** から画像を選ぶ、またはウィンドウに画像を **ドラッグ & ドロップ** する。
3. 右パネルで **モード**（線画 / カラー）と各スライダーを調整し、プレビューで結果を確認する。
4. **「SVG保存」** を押し、保存先フォルダとファイル名を選んで書き出す。

## 補足（macOS）

macOS アプリはサンドボックスで動作するため、ファイルの開く / 保存ダイアログには
`com.apple.security.files.user-selected.read-write` の entitlement が必要です。
本リポジトリでは `macos/Runner/DebugProfile.entitlements` および `Release.entitlements`
に設定済みです。

## 使用パッケージ

| パッケージ | 用途 |
|---|---|
| [`image`](https://pub.dev/packages/image) | 画像デコード・ピクセル操作・エンコード |
| [`flutter_svg`](https://pub.dev/packages/flutter_svg) | SVG プレビュー描画 |
| [`file_selector`](https://pub.dev/packages/file_selector) | 開く / 保存ダイアログ |
| [`desktop_drop`](https://pub.dev/packages/desktop_drop) | ドラッグ & ドロップ |
