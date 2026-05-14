# Logged Shell (PowerShell + cmd)

Windowsで実行したコマンドの情報を、`JSONL`（1行1JSON）で記録する最小構成です。

## できること

- `powershell` または `cmd` のコマンドを実行
- 実行時刻（UTC）
- 実行時間（ms）
- 実行コマンド
- 標準出力/標準エラー（統合）
- 終了コード

をログに残します。

## ファイル

- `logged-shell.ps1`: 実行とログ記録を行う本体
- `command-log-YYYYMMDD.jsonl`: ログ出力先（初回実行で生成）

## 使い方

### 1) PowerShellコマンドを実行して記録

```powershell
.\logged-shell.ps1 powershell "Get-Date"
```

### 2) cmdコマンドを実行して記録

```powershell
.\logged-shell.ps1 cmd "dir"
```

### 3) ログファイルを指定

```powershell
.\logged-shell.ps1 powershell "Get-ChildItem" -LogPath ".\logs\command-log.jsonl"
```

この場合、実際の出力は `.\logs\command-log-YYYYMMDD.jsonl` になります。

### 4) インタラクティブモード

```powershell
.\logged-shell.ps1 -Interactive
```

または引数なしでもインタラクティブモードで起動します:

```powershell
.\logged-shell.ps1
```

終了したいときは `shell` または `command` の入力で `exit` を入力してください。

## ログ例（1行）

```json
{"startedAtUtc":"2026-05-14T06:20:00.0000000Z","endedAtUtc":"2026-05-14T06:20:00.1200000Z","durationMs":120,"shell":"powershell","command":"Get-Date","exitCode":0,"output":"Thursday, May 14, 2026 3:20:00 PM","host":"MY-PC","user":"john"}
```

## 運用のヒント

- 監査用途ならログを定期バックアップ
- 同じ日の実行結果は同一ファイルに追記
- 必要なら次段階で「署名付きログ」や「Windows Event Log連携」に拡張可能
