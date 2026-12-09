# Sumidemae（炭手前）— 自分用アクティビティモニタ

マシンの「火加減」を落ち着いて見守るための macOS アプリです。Temae（点前）や Chanoma（茶の間）と同じ茶室の道具として並ぶものを目指します。

## 名前とアイコン

炭手前は、茶道で炉に炭をつぎ、火加減を整える所作です。マシンの負荷を見て整えるアプリにちょうどよく、Temae（点前）とも対になります。

アイコンは、上から見た四角い炉です。木肌の炉縁の中に灰が敷かれ、炭が三本、赤くおこっています。茶釜の Temae、楽茶碗の Chanoma と並べたときに同じ茶室の道具に見えるよう、同じ生成りのタイルに描いています。

アイコンは `scripts/make_icon.swift` で描いています。形や色を変えたら、次のコマンドで全サイズを作り直せます。

```sh
swift scripts/make_icon.swift
```

## 見立て

| 指標 | 見立て |
|---|---|
| CPU | 炉の炭。コアごとに一本ずつ、負荷に応じて赤くおこる |
| メモリ | 水指の水位。メモリが逼迫したら水が濁る |
| 熱 | 釜の湯気。`thermalState` が上がるほど湯気が立つ |
| プロセス | 席に来ている客。終了は「お引き取り願う」 |
| ポート | 戸口。LISTEN しているポートと、その番をしている客 |
| ディスク | 蔵（MVP の後） |
| ネットワーク | 筧（かけい）を流れる水（MVP の後） |

## 最初に作る範囲（MVP）

1. **火加減（上の帯）**：炉の炭（コアごとの CPU）、水指（メモリの使用量と逼迫度）、釜の湯気（熱の状態）。2 秒ごとに更新します。
2. **客（プロセス一覧）**：CPU・メモリ・名前・PID で並べ替えられ、名前で絞り込めます。選んで「お引き取り願う」で SIGTERM、⌥ を押しながらだと SIGKILL を送ります（確認あり）。
3. **戸口（LISTEN ポート一覧）**：ポート、アドレス、プロセス、PID を並べ、その場で止められます。

MVP に入れないもの（次の段階）：プロジェクト単位の集約、消し忘れ dev サーバーの検出、メニューバー常駐、ディスクとネットワーク、Temae との連携。

## Temae との関係

炭手前は Temae とは別のアプリです。MVP では連携しません。

後で連携するときは、Temae が席ごとのシェルの PID を `~/Library/Application Support/dev.ikeyu.temae/` のファイルに書き、炭手前がそれを読んで、席ごとに子プロセスの CPU とメモリを束ねて見せる形を考えています。

## 本家にない、自分用の機能（これから）

- **Temae と連携**：Temae の席（PTY）ごとに、子プロセスの CPU とメモリをまとめて見せる。Temae 側にも小さく火加減を出す
- **プロジェクト単位でまとめる**：node / docker / flutter / Claude Code などのプロセスを、作業ディレクトリごとに束ねる
- **片付け**：長い時間動いているだけの dev サーバーやゾンビを知らせる
- **メニューバー常駐**：小さな炭のアイコンが負荷に応じて光る

## 仕組み

Flutter（macOS）で画面を作り、数値は Swift 側（`macos/Runner/SystemProbe.swift`）で取って MethodChannel `dev.ikeyu.sumidemae/probe` で渡します。

| メソッド | 中身 |
|---|---|
| `snapshot` | コアごとの CPU、メモリ、熱、プロセス一覧（CPU% は前回との差分から計算） |
| `listeningPorts` | `lsof -iTCP -sTCP:LISTEN -nP -F` の結果 |
| `signal` | `kill(pid, sig)`。自分のプロセス以外は失敗することがある |

使っている API：

- プロセス：`proc_listallpids`、`proc_pidinfo(PROC_PIDTASKINFO / PROC_PIDTBSDINFO)`、`proc_pidpath`
- コアごとの CPU：`host_processor_info`
- メモリ：`host_statistics64`、`sysctl kern.memorystatus_vm_pressure_level`
- 熱：`ProcessInfo.thermalState`

注意していること：

- Apple Silicon では `pti_total_user` / `pti_total_system` の単位が mach ticks。`mach_timebase_info` で ns に換算しないと CPU% が大きくずれる
- App Sandbox は切っている（自分用なので問題なし）。root 所有のプロセスは取れない情報がある
- 本家の「エネルギー影響」は非公開の計算なので、再現しない

## 必要なもの

- Flutter
- Xcode

## 開発

```sh
flutter run -d macos     # 起動
flutter test             # テスト
flutter analyze          # 静的解析
```
