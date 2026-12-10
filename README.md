# Sumidemae（炭手前）— 自分用アクティビティモニタ

マシンの負荷を落ち着いて見守るための macOS アプリです。Temae（点前）や Chanoma（茶の間）と同じ茶室の道具として並ぶものを目指します。

## 名前とアイコン

炭手前は、茶道で炉に炭をつぎ、火加減を整える所作です。マシンの負荷を見て整えるアプリにちょうどよく、Temae（点前）とも対になります。

アイコンは、上から見た四角い炉です。木肌の炉縁の中に灰が敷かれ、炭が三本、赤くおこっています。茶釜の Temae、楽茶碗の Chanoma と並べたときに同じ茶室の道具に見えるよう、同じ生成りのタイルに描いています。

アイコンは `scripts/make_icon.swift` で描いています。形や色を変えたら、次のコマンドで全サイズを作り直せます。

```sh
swift scripts/make_icon.swift
```

## イラスト

茶室の見立てはイラストだけに使い、画面の文字は一般的な用語にします。

| 指標 | イラスト |
|---|---|
| CPU | 炉の炭。コアごとに一本ずつ、負荷に応じて赤くおこる |
| メモリ | 水指の水位。メモリが逼迫したら水が濁る |
| 温度 | 釜の湯気。`thermalState` が上がるほど湯気が立つ |

## 最初に作る範囲（MVP）

1. **上の帯**：CPU（コアごと）、メモリ（使用量と逼迫度）、温度（熱の状態）。2 秒ごとに更新します。
2. **プロセス一覧**：「すべて」「CPU」「メモリ」「電力」「ディスク」「ネットワーク」で列を切り替えられ、どの列でも並べ替えられます。名前で絞り込めます。選んで「終了」で SIGTERM、⌥ を押しながらだと SIGKILL を送ります（確認あり）。
3. **ポート一覧（LISTEN）**：ポート、アドレス、プロセス、PID を並べ、その場で止められます。

4. **概要**：直近 5 分のネットワーク、ディスクの読み書き、CPU と GPU、メモリのグラフと、ストレージの空き、電源、システムの情報。

入れないもの（次の段階）：プロジェクト単位の集約、消し忘れ dev サーバーの検出、メニューバー常駐、Temae との連携。

## Temae との関係

Sumidemae は Temae とは別のアプリです。MVP では連携しません。

後で連携するときは、Temae がタブごとのシェルの PID を `~/Library/Application Support/dev.ikeyu.temae/` のファイルに書き、Sumidemae がそれを読んで、タブごとに子プロセスの CPU とメモリを束ねて見せる形を考えています。

## 本家にない、自分用の機能（これから）

- **Temae と連携**：Temae のタブ（PTY）ごとに、子プロセスの CPU とメモリをまとめて見せる。Temae 側にも小さく CPU 使用率を出す
- **プロジェクト単位でまとめる**：node / docker / flutter / Claude Code などのプロセスを、作業ディレクトリごとに束ねる
- **片付け**：長い時間動いているだけの dev サーバーやゾンビを知らせる
- **メニューバー常駐**：小さな炭のアイコンが負荷に応じて光る

## 仕組み

Flutter（macOS）で画面を作り、数値は Swift 側（`macos/Runner/` の `SystemProbe.swift`、`MachineProbe.swift`、`ProcessProbe.swift`）で取って MethodChannel `dev.ikeyu.sumidemae/probe` で渡します。

| メソッド | 中身 |
|---|---|
| `snapshot` | コアごとの CPU、メモリ、熱、プロセス一覧、ディスク、ネットワーク、ストレージ、GPU、電源（毎秒の値は前回との差分から計算）。`detail` を渡すと `top` の値も読む |
| `listeningPorts` | `lsof -iTCP -sTCP:LISTEN -nP -F` の結果 |
| `signal` | `kill(pid, sig)`。自分のプロセス以外は失敗することがある |

使っている API：

- プロセス：`proc_listallpids`、`proc_pidinfo(PROC_PIDTASKINFO / PROC_PIDTBSDINFO)`、`proc_pidpath`
- コアごとの CPU：`host_processor_info`
- メモリ：`host_statistics64`、`sysctl kern.memorystatus_vm_pressure_level`
- 熱：`ProcessInfo.thermalState`
- ディスク：IOKit の `IOBlockStorageDriver`、プロセスごとは `proc_pid_rusage`
- ネットワーク：`sysctl` の `IFMIB_IFDATA`（`getifaddrs` などは 32 ビットに丸められる）、プロセスごとは `nettop`（開いている接続の分だけ）
- GPU：IOKit の `IOAccelerator` とそのクライアント
- 電源：IOKit の `AppleSmartBattery`、`IOPMCopyAssertionsByProcess`
- ほかのユーザーのプロセス：`ps`。エネルギー影響、Mach ポート、圧縮、アイドル復帰は `top`（プロセス一覧を開いている間だけ、10 秒ごと）

注意していること：

- Apple Silicon では `pti_total_user` / `pti_total_system` の単位が mach ticks。`mach_timebase_info` で ns に換算しないと CPU% が大きくずれる
- App Sandbox は切っている（自分用なので問題なし）。root 所有のプロセスのディスクの読み書きは取れない
- 「エネルギー影響」は `top` の POWER。本家の値とは少しずれることがある
- 本家にあってここにないもの：App Nap、サンドボックスの有無（公開 API がない）

## 必要なもの

- Flutter
- Xcode

## 開発

```sh
flutter run -d macos     # 起動
flutter test             # テスト
flutter analyze          # 静的解析
```
