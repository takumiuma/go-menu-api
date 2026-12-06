resource "google_secret_manager_secret" "database_url" {
  secret_id = "${var.service_name}-database-url"

  replication {
    auto {}
  }

  depends_on = [google_project_service.apis]
}

# 書き込み専用属性なので、接続文字列は state に残らない。
# 書き直すとき（Neon でパスワードを変えた場合など）は var.database_url_version を 1 つ増やす
resource "google_secret_manager_secret_version" "database_url" {
  secret                 = google_secret_manager_secret.database_url.id
  secret_data_wo         = ephemeral.neon_connection_uri.this.uri
  secret_data_wo_version = var.database_url_version
}

resource "google_secret_manager_secret_iam_member" "runtime_database_url" {
  secret_id = google_secret_manager_secret.database_url.id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.runtime.member
}
