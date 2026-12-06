# Cloud Run + IAP + Neon へのデプロイ手順

フロントエンド（vue-menu）と API を 1 つの Cloud Run サービスで同一オリジン配信し、
IAP（Identity-Aware Proxy）で許可した Google アカウントだけがアクセスできる非公開環境を作る手順です。

```
ブラウザ ──(Googleログイン)──▶ IAP ──▶ Cloud Run (go-menu)
                                          ├─ /       … Nuxt の静的ファイル
                                          └─ /v1/*   … Gin の API ──▶ Neon (PostgreSQL)
```

## 環境変数

| 変数 | 用途 |
| --- | --- |
| `DATABASE_URL` | Neon の接続文字列（`postgresql://...?sslmode=require`）。指定時は `DATASOURCE_*` より優先 |
| `DATASOURCE_HOST` / `_PORT` / `_USERNAME` / `_PASSWORD` / `_NAME` | 個別指定する場合の接続情報 |
| `DATASOURCE_SSLMODE` | 既定 `require`。ローカルの Postgres なら `disable` |
| `AUTH0_DOMAIN` / `AUTH0_AUDIENCE` | Auth0 の JWT 検証用 |
| `STATIC_DIR` | フロントの静的ファイルを配信するディレクトリ。Docker イメージでは `/app/public` |
| `CORS_ALLOW_ORIGINS` | カンマ区切り。未指定なら全許可（同一オリジン配信では不要） |
| `PORT` | 待ち受けポート。未指定なら 8080 |

## 構成の管理

| 対象 | 管理方法 |
| --- | --- |
| GCP のリソース（API 有効化、Artifact Registry、Secret Manager、サービスアカウント、Cloud Run、IAP、Workload Identity 連携、予算アラート） | Terraform（`terraform/`） |
| Neon のプロジェクト・DB・ロール、接続文字列の Secret Manager への登録 | Terraform（`terraform/`） |
| イメージのビルドとデプロイ | GitHub Actions（`.github/workflows/deploy.yml`）。master への push で実行 |
| state 用の GCS バケット、IAP 用の OAuth クライアント | 初回のみ手作業 |

Terraform は手元で実行します。Cloud Run のイメージは GitHub Actions が差し替えるため、Terraform では追跡しません（`ignore_changes`）。

## 1. 事前準備（初回のみ）

必要なもの: Terraform 1.11 以上、gcloud、課金を有効にした GCP プロジェクト、Neon のアカウント

```bash
PROJECT_ID=your-project
REGION=asia-northeast1

gcloud auth login
gcloud auth application-default login
gcloud config set project $PROJECT_ID

# Terraform の state を保存するバケット
gcloud storage buckets create gs://$PROJECT_ID-tfstate --location=$REGION \
  --uniform-bucket-level-access --public-access-prevention
gcloud storage buckets update gs://$PROJECT_ID-tfstate --versioning
```

### Neon の API キー

Neon のコンソールで組織の API キーを作成し、Terraform を実行するシェルで環境変数に設定する。

```bash
export NEON_API_KEY=xxxx
```

Neon のリージョンは `neon_region_id`（既定はシンガポールの `aws-ap-southeast-1`）で指定する。
使えるリージョンは [Neon のドキュメント](https://neon.com/docs/introduction/regions) で確認する。

### IAP 用の OAuth クライアント（組織に属さない個人プロジェクトの場合）

個人プロジェクトでは Google 管理の OAuth クライアントが使えないため、コンソールで作成する
（[Enable IAP for external applications](https://cloud.google.com/iap/docs/custom-oauth-configuration)）。

1. 「Google Auth Platform」でブランディング（アプリ名・サポートメール）を設定し、対象を「外部」にする。
   公開ステータスが「テスト」の場合は、自分のアカウントをテストユーザーに追加する
2. 「クライアント」で種類「ウェブアプリケーション」のクライアントを作成する
3. 作成したクライアントの承認済みリダイレクト URI に次を追加する
   `https://iap.googleapis.com/v1/oauth/clientIds/<クライアントID>:handleRedirect`
4. クライアント ID とシークレットを `terraform.tfvars` の `iap_oauth_client_id` / `iap_oauth_client_secret` に設定する

## 2. Terraform の実行

```bash
cd terraform
cp backend.hcl.example backend.hcl            # バケット名を設定
cp terraform.tfvars.example terraform.tfvars  # 値を設定

terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

初回は Cloud Run がプレースホルダーのイメージ（hello）で作成される。

- テーブルとジャンル・カテゴリのマスターデータは、API の起動時に AutoMigrate とシードで自動作成される
- 接続文字列は Secret Manager の書き込み専用属性で登録するため、Terraform の state には残らない。
  Neon でパスワードを変えたときは `database_url_version` を 1 つ増やして apply すると書き直される
- Neon のプロジェクトには `prevent_destroy`、Cloud Run には `deletion_protection` を設定している。
  本当に削除するときは、これらを外してから `terraform destroy` する
- Neon のプロバイダはベータ版のため、バージョンを固定している。更新するときは `versions.tf` を書き換えて
  `terraform init -upgrade` を手元で実行し、plan を確認してから apply する
- 初回の `terraform init` で作られる `.terraform.lock.hcl` はコミットする

## 3. GitHub Actions の設定

```bash
# Terraform の出力から、リポジトリ変数を設定するコマンドを表示して実行する
terraform output -raw github_variables_commands

# フロントにビルド時に埋め込む Auth0 の公開設定
gh variable set AUTH0_DOMAIN --repo takumiuma/go-menu-api --body 'xxx.auth0.com'
gh variable set AUTH0_CLIENT_ID --repo takumiuma/go-menu-api --body 'xxxx'
```

`.github/workflows/deploy.yml` は master への push で実行され、イメージのビルド → Artifact Registry への
push → `gcloud run deploy`（イメージの差し替えのみ）を行う。認証は Workload Identity 連携で、
サービスアカウントの鍵は使わない。デプロイを許可するのは `takumiuma/go-menu-api` の master だけ。

- フロントエンド（vue-menu）だけを更新したときは、Actions の画面から Deploy を手動実行する
  （`vue_menu_ref` で vue-menu のブランチを指定できる）
- ワークフローを追加・変更したら `gh actions-lock` で `.github/workflows/actions.lock` を更新する

## 4. 動作確認

- 未ログインのブラウザで URL を開くと Google ログインに飛ばされること
- 許可したアカウントでログインするとメニュー一覧が表示されること
- お気に入り（Auth0 認証が必要な API）が使えること
  - IAP は `Authorization` ヘッダーも認証情報として解釈する場合がある。ブラウザからの通常アクセスでは
    IAP の Cookie が使われるが、401 になる場合は Auth0 トークンを別ヘッダーで送る対応を検討する

## ローカル開発

```bash
docker run --rm -e POSTGRES_PASSWORD=postgres -e POSTGRES_DB=menu -p 5432:5432 postgres:17

DATASOURCE_HOST=localhost DATASOURCE_PORT=5432 DATASOURCE_USERNAME=postgres \
DATASOURCE_PASSWORD=postgres DATASOURCE_NAME=menu DATASOURCE_SSLMODE=disable \
go run main.go
```
