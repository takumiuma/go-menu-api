terraform {
  # Secret Manager の書き込み専用属性（secret_data_wo）に ephemeral な値を渡すため 1.11 以上が必要
  required_version = ">= 1.11"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = "~> 8.12"
    }
    neon = {
      source = "neondatabase/neon"
      # ベータ版はバージョンを完全一致で指定しないとインストールされない
      version = "0.19.0-beta.5"
    }
  }

  # バケット名は backend.hcl で渡す（terraform init -backend-config=backend.hcl）
  backend "gcs" {
    prefix = "go-menu"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region

  # 予算（Billing Budgets API）をユーザー認証で操作するために必要
  user_project_override = true
  billing_project       = var.project_id
}

provider "google-beta" {
  project = var.project_id
  region  = var.region
}

# API キーは環境変数 NEON_API_KEY で渡す
provider "neon" {}
