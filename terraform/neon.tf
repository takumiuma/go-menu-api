resource "neon_project" "this" {
  name                      = var.service_name
  org_id                    = var.neon_org_id
  region_id                 = var.neon_region_id
  pg_version                = var.neon_pg_version
  history_retention_seconds = var.neon_history_retention_seconds

  database_name = var.neon_database_name
  database_user = var.neon_role_name

  # DB ごと消えるのを防ぐ。本当に消すときはこの行を外してから destroy する
  lifecycle {
    prevent_destroy = true
  }
}

# 接続文字列（パスワードを含む）は ephemeral リソースで取得し、state には保存しない
ephemeral "neon_connection_uri" "this" {
  project_id  = neon_project.this.id
  branch_id   = neon_project.this.branch.id
  endpoint_id = neon_project.this.primary_compute.id
  database    = neon_project.this.database_name
  role        = neon_project.this.database_user
}
