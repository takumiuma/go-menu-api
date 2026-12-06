data "google_project" "this" {
  project_id = var.project_id
}

locals {
  apis = [
    "artifactregistry.googleapis.com",
    "billingbudgets.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "iap.googleapis.com",
    "run.googleapis.com",
    "secretmanager.googleapis.com",
    "sts.googleapis.com",
  ]

  image_repository = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.this.repository_id}/${var.service_name}"
}

resource "google_project_service" "apis" {
  for_each = toset(local.apis)

  service            = each.value
  disable_on_destroy = false
}

# ---- Artifact Registry ----

resource "google_artifact_registry_repository" "this" {
  repository_id = var.service_name
  location      = var.region
  format        = "DOCKER"
  description   = "go-menu（API＋フロントエンド）のイメージ"

  # 無料枠（0.5 GB）に収まるよう、新しい 3 件だけ残す
  cleanup_policy_dry_run = false
  cleanup_policies {
    id     = "keep-recent"
    action = "KEEP"
    most_recent_versions {
      keep_count = 3
    }
  }
  cleanup_policies {
    id     = "delete-old"
    action = "DELETE"
    condition {
      older_than = "86400s"
    }
  }

  depends_on = [google_project_service.apis]
}

# ---- サービスアカウント ----

# Cloud Run の実行用
resource "google_service_account" "runtime" {
  account_id   = "${var.service_name}-run"
  display_name = "go-menu Cloud Run 実行用"

  depends_on = [google_project_service.apis]
}

# GitHub Actions からのデプロイ用
resource "google_service_account" "deployer" {
  account_id   = "${var.service_name}-deployer"
  display_name = "go-menu GitHub Actions デプロイ用"

  depends_on = [google_project_service.apis]
}
