# VS Code ワイヤレスデバッグ設定（Windows / Android）

最終更新: 2026-12-26

スマホ（Android）と PC を Wi-Fi 経由の ADB でつなぎ、VS Code の Flutter 拡張から
通常どおりデバッグ（ブレークポイント・ホットリロード）するための設定です。

前提:
- PC とスマホが同じ Wi-Fi にいること
- Android SDK の `adb` が使えること（PATH か `%LOCALAPPDATA%\Android\Sdk\platform-tools`）
- VS Code に Dart / Flutter 拡張が入っていること（`.vscode/extensions.json` で推奨済み）
- Flutter SDK の場所が VS Code の `dart.flutterSdkPath` と一致していること
  （消えている場合は Flutter SDK フォルダを復元／配置してから確認）

## 初回だけ: ペアリング（Android 11 以上のワイヤレスデバッグ）

1. スマホ: 設定 → 開発者向けオプション → ワイヤレスデバッグ を ON
2. スマホ: 「ペアリングコードでデバイスをペア設定」をタップし、
   表示される **IP:ポート** と **6桁コード** をメモ
3. VS Code: `Ctrl+Shift+P` → `Tasks: Run Task` →
   **ADB: ワイヤレス ペアリング (初回のみ)** を実行
4. IP:ポートとコードを入力すると、ペアリング後に自動で接続まで行います

## 2回目以降: デバッグ開始

1. スマホ: ワイヤレスデバッグを ON にしておく（同じ Wi-Fi）
2. VS Code: 左の「実行とデバッグ」から
   **Flutter: Android 実機 (ワイヤレス自動接続)** を選んで開始
   - 開始前に `ADB: ワイヤレス接続 (自動検出)` タスクが自動実行され、
     mDNS で見つけた端末に接続します
3. 端末が複数ある場合だけ、右下のステータスバーでスマホを選択します
   （一度選ぶとプロジェクトで記憶されます）

> Android 11+ の接続ポートはワイヤレスデバッグを ON にするたびに変わりますが、
> スクリプトは mDNS のサービス名から自動で探すのでポートを控える必要はありません。
>
> mDNS で見つからない場合（画面 OFF 中・ルーターが mDNS を遮断・`adb tcpip` 接続など）は、
> 前回接続に成功したアドレスを自動で再試行します（`%LOCALAPPDATA%\kif-damari\adb_wireless_last.txt` に保存）。
> 一度も接続したことがない環境では、下の手順で 1 回だけ手動接続してください。

## 手動・代替手順

PowerShell から直接実行する場合:

```powershell
# 自動検出して接続
powershell -ExecutionPolicy Bypass -File scripts/adb_wireless.ps1 connect

# スマホのワイヤレスデバッグ画面に出ている IP:ポートを指定して接続
powershell -ExecutionPolicy Bypass -File scripts/adb_wireless.ps1 connect -Address 192.168.1.23:37000

# 状態確認（adb devices / adb mdns services）
powershell -ExecutionPolicy Bypass -File scripts/adb_wireless.ps1 status
```

### USB 経由で Wi-Fi 接続に切り替える（Android 10 以前・mDNS が使えない環境）

1. スマホを USB でつなぎ、USB デバッグを ON
2. VS Code: `Tasks: Run Task` → **ADB: USB端末をWi-Fi接続に切替 (adb tcpip)**
3. 接続できたら USB ケーブルを抜いて OK（スマホ再起動後は再度この手順が必要）

## つながらないときのチェック

- スマホと PC が同じ Wi-Fi にいるか（ゲスト Wi-Fi / テザリングの端末間隔離に注意）
- スマホの「ワイヤレスデバッグ」が ON のままか（スリープ・再起動で OFF になることあり）
- まず **ADB: 接続状態を表示** タスクで `adb devices` と mDNS を確認
- ルーターが mDNS（UDP 5353）を遮断している場合は、スマホの
  ワイヤレスデバッグ画面の IP:ポートを `-Address` で指定して手動接続する
  （成功したアドレスは保存され、次回から自動接続のフォールバックに使われる）
- 前回のアドレスでもつながらない場合は、スマホ側で IP やポートが変わっている。
  ワイヤレスデバッグ画面の IP:ポートで `-Address` を指定し直すか、
  ペアリングをやり直す
- `unauthorized` / `failed to authenticate` の場合:
  スマホのワイヤレスデバッグを OFF→ON、またはペアリングを削除して再ペアリング
- 端末が重複して表示された場合は `adb disconnect <古いシリアル>` で整理する
- VS Code の Flutter が「No devices」になる場合は、
  `dart.flutterSdkPath` のフォルダが存在するか、`adb` が見えるかを確認する

## 追加ファイル

- `.vscode/launch.json` — ワイヤレス実機用の Flutter 起動構成
- `.vscode/tasks.json` — 接続 / ペアリング / tcpip / 状態確認タスク
- `.vscode/extensions.json` — 推奨拡張（Dart / Flutter）
- `scripts/adb_wireless.ps1` — ADB ワイヤレス接続ヘルパー（Windows PowerShell 対応）

アプリ側のコード・Manifest・権限は変更していません（debug 用の INTERNET 権限は既存）。
