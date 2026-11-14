# 麻雀カウンタ

四人麻雀・半荘戦で、自分の局数・和了回数・放銃回数・副露局数を記録する個人向けFlutterアプリ。端末内SQLiteで保存し、アカウントや通信なしで利用する。

## 初期版の実装

- ホームの累計統計と、半荘の開始／再開
- 対局中の＋／−操作、自動保存、終了確認・破棄
- 履歴・半荘別成績、編集・確認付き削除
- 合計局数を分母にした和了率・放銃率・副露率
- 前面表示中の画面点灯設定

初期版のコードを実装済み。静的解析・Flutterテスト6件・Android debug APKビルドに加え、Android 17エミュレーターで記録復元・終了保存・履歴編集／削除・点灯設定を確認済みです。実機などの未確認範囲は [検証状況](docs/verification.md) を参照してください。

## 開発

作成環境: Flutter 3.47.9 / Dart 3.13.7。Androidを優先し、iOS用プロジェクトも含む。iOSのビルドにはMacとXcodeが必要。

```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d emulator-5556
```

PowerShellでテストからAPK作成までまとめて実行する場合:

```powershell
./tool/verify.ps1
```

Android SDKにはNDK 28.2.13676358が必要。APKは `build/app/outputs/flutter-apk/app-debug.apk` に生成される。公開用の署名設定は未実施。

## 記録ルール

各局の開始時に局数を加算。副露は1局に1回で、暗槓を除く。進行中の半荘は累計に含めない。途中終了する場合は未完了局の入力を取り除いて保存する。履歴で押し間違いを修正できる。

バックアップ・端末間同期は未実装。アプリのアンインストールやデータ消去で記録が失われる。

## ドキュメント

- [初期版の要件定義書](docs/20261111_麻雀カウンタ_要件定義書.pdf)
- [実装設計](docs/design.md)
- [検証状況](docs/verification.md)

`lib/domain.dart` が集計と入力ルール、`storage.dart` が永続化、`controller.dart` が操作と保存の調整、`main.dart` が画面を担当する。
