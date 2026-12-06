# IAP のサービスエージェント（API を有効にしただけでは作られないことがあるので明示的に作る）
resource "google_project_service_identity" "iap" {
  provider = google-beta

  project = var.project_id
  service = "iap.googleapis.com"

  depends_on = [google_project_service.apis]
}

# IAP から Cloud Run を呼び出せるようにする
resource "google_cloud_run_v2_service_iam_member" "iap_invoker" {
  name     = google_cloud_run_v2_service.this.name
  location = google_cloud_run_v2_service.this.location
  role     = "roles/run.invoker"
  member   = google_project_service_identity.iap.member
}

# アクセスを許可するアカウント
resource "google_iap_web_cloud_run_service_iam_member" "accessors" {
  for_each = toset(var.iap_members)

  location               = google_cloud_run_v2_service.this.location
  cloud_run_service_name = google_cloud_run_v2_service.this.name
  role                   = "roles/iap.httpsResourceAccessor"
  member                 = each.value
}

# 組織に属さない個人プロジェクトでは、Google 管理の OAuth クライアントが使えないため
# 手動で作成した OAuth クライアントを IAP に設定する
resource "google_iap_settings" "this" {
  count = var.iap_oauth_client_id == null ? 0 : 1

  name = "projects/${data.google_project.this.number}/iap_web/cloud_run-${var.region}/services/${google_cloud_run_v2_service.this.name}"

  access_settings {
    oauth_settings {
      client_id     = var.iap_oauth_client_id
      client_secret = var.iap_oauth_client_secret
    }
  }
}
