variable "project_id" {
  description = "GCP のプロジェクト ID"
  type        = string
}

variable "region" {
  description = "Cloud Run などのリージョン"
  type        = string
  default     = "asia-northeast1"
}

variable "service_name" {
  description = "Cloud Run のサービス名（Artifact Registry のリポジトリ名にも使う）"
  type        = string
  default     = "go-menu"
}

variable "github_repository" {
  description = "デプロイを許可する GitHub リポジトリ（owner/name）"
  type        = string
  default     = "takumiuma/go-menu-api"
}

variable "github_deploy_ref" {
  description = "デプロイを許可するブランチの ref"
  type        = string
  default     = "refs/heads/master"
}

# ---- IAP ----

variable "iap_members" {
  description = "アクセスを許可するアカウント（例: [\"user:you@gmail.com\"]）"
  type        = list(string)
}

variable "iap_oauth_client_id" {
  description = "IAP 用のカスタム OAuth クライアント ID。組織に属さない個人プロジェクトでは必須"
  type        = string
  default     = null
}

variable "iap_oauth_client_secret" {
  description = "IAP 用のカスタム OAuth クライアントシークレット"
  type        = string
  default     = null
  sensitive   = true
}

# ---- Auth0 ----

variable "auth0_domain" {
  description = "Auth0 のドメイン（API の JWT 検証用）"
  type        = string
}

variable "auth0_audience" {
  description = "Auth0 の Audience（API の JWT 検証用）"
  type        = string
}

# ---- Neon ----

variable "neon_org_id" {
  description = "Neon の組織 ID（個人の API キーを使う場合などに指定）"
  type        = string
  default     = null
}

variable "neon_region_id" {
  description = "Neon のリージョン ID。Cloud Run（東京）に近いのはシンガポール"
  type        = string
  default     = "aws-ap-southeast-1"
}

variable "neon_pg_version" {
  description = "PostgreSQL のメジャーバージョン"
  type        = number
  default     = 17
}

variable "neon_history_retention_seconds" {
  description = "履歴の保持期間（秒）。Free プランの上限を超えるとエラーになる"
  type        = number
  default     = 21600
}

variable "neon_database_name" {
  description = "データベース名"
  type        = string
  default     = "menu"
}

variable "neon_role_name" {
  description = "データベースのロール名"
  type        = string
  default     = "menu_owner"
}

variable "database_url_version" {
  description = "Secret Manager に接続文字列を書き直したいときに 1 つ増やす"
  type        = number
  default     = 1
}

# ---- 予算アラート ----

variable "billing_account_id" {
  description = "請求先アカウント ID（例: 012345-6789AB-CDEF01）。null なら予算アラートを作らない"
  type        = string
  default     = null
}

variable "budget_amount" {
  description = "予算額（請求先アカウントの通貨の整数）"
  type        = number
  default     = 1500
}

variable "budget_currency_code" {
  description = "予算の通貨（請求先アカウントの通貨と一致させる。null なら請求先アカウントの通貨）"
  type        = string
  default     = null
}
