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

## 1. Neon

1. Neon でプロジェクトを作成する（リージョンは Cloud Run のリージョンに近いもの）
2. 接続文字列（pooled でない直接接続のもの）を控える
3. テーブルとジャンル・カテゴリのマスターデータは、API の起動時に AutoMigrate とシードで自動作成される

## 2. GCP の準備

```bash
PROJECT_ID=your-project
REGION=asia-northeast1

gcloud config set project $PROJECT_ID
gcloud services enable run.googleapis.com cloudbuild.googleapis.com \
  artifactregistry.googleapis.com secretmanager.googleapis.com iap.googleapis.com

# シークレット登録
printf '%s' 'postgresql://...' | gcloud secrets create database-url --data-file=-
```

Cloud Run の実行サービスアカウントに `roles/secretmanager.secretAccessor` を付与しておく。

> 予算アラート（例: 月 10 ドル）を Billing で設定しておくと、クレジット超過に気付ける。

## 3. ビルドとデプロイ

```bash
# Artifact Registry のリポジトリ作成（初回のみ）
gcloud artifacts repositories create go-menu --repository-format=docker --location=$REGION
gcloud auth configure-docker $REGION-docker.pkg.dev

# イメージのビルド（Auth0 の公開設定はフロントにビルド時に埋め込まれる）
docker build \
  --build-arg AUTH0_DOMAIN=xxx.auth0.com \
  --build-arg AUTH0_CLIENT_ID=xxxx \
  -t $REGION-docker.pkg.dev/$PROJECT_ID/go-menu/go-menu .
docker push $REGION-docker.pkg.dev/$PROJECT_ID/go-menu/go-menu

gcloud run deploy go-menu \
  --image=$REGION-docker.pkg.dev/$PROJECT_ID/go-menu/go-menu \
  --region=$REGION \
  --min-instances=0 \
  --max-instances=1 \
  --no-allow-unauthenticated \
  --iap \
  --set-secrets=DATABASE_URL=database-url:latest \
  --set-env-vars=AUTH0_DOMAIN=xxx.auth0.com,AUTH0_AUDIENCE=xxxx
```

フロントは `VUE_MENU_REF`（既定 `master`）のブランチからビルドされる。別ブランチを試す場合は
`--build-arg VUE_MENU_REF=develop` を付ける。

## 4. IAP の設定

1. IAP サービスエージェントに Cloud Run の起動権限を付与する（コンソールで有効化した場合は自動）
   ```bash
   PROJECT_NUMBER=$(gcloud projects describe $PROJECT_ID --format='value(projectNumber)')
   gcloud run services add-iam-policy-binding go-menu --region=$REGION \
     --member=serviceAccount:service-$PROJECT_NUMBER@gcp-sa-iap.iam.gserviceaccount.com \
     --role=roles/run.invoker
   ```
2. アクセスを許可する Google アカウントを追加する
   ```bash
   gcloud iap web add-iam-policy-binding --resource-type=cloud-run \
     --service=go-menu --region=$REGION \
     --member=user:you@gmail.com --role=roles/iap.httpsResourceAccessor
   ```
3. 組織に属さない個人プロジェクトの場合は、カスタム OAuth クライアントの設定が必要
   （[Enable IAP for external applications](https://cloud.google.com/iap/docs/custom-oauth-configuration)）

## 5. 動作確認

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
