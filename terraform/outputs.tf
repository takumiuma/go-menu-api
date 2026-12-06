output "service_url" {
  description = "Cloud Run の URL（IAP で保護される）"
  value       = google_cloud_run_v2_service.this.uri
}

output "image_repository" {
  description = "イメージの push 先"
  value       = local.image_repository
}

output "neon_project_id" {
  description = "Neon のプロジェクト ID"
  value       = neon_project.this.id
}

output "github_variables_commands" {
  description = "GitHub Actions 用のリポジトリ変数を設定するコマンド"
  value       = <<-EOT
    gh variable set GCP_PROJECT_ID --repo ${var.github_repository} --body '${var.project_id}'
    gh variable set GCP_REGION --repo ${var.github_repository} --body '${var.region}'
    gh variable set GCP_WIF_PROVIDER --repo ${var.github_repository} --body '${google_iam_workload_identity_pool_provider.github.name}'
    gh variable set GCP_DEPLOY_SERVICE_ACCOUNT --repo ${var.github_repository} --body '${google_service_account.deployer.email}'
    gh variable set CLOUD_RUN_SERVICE --repo ${var.github_repository} --body '${google_cloud_run_v2_service.this.name}'
    gh variable set IMAGE_REPOSITORY --repo ${var.github_repository} --body '${local.image_repository}'
  EOT
}
