# Deployment Guide

This guide covers how to deploy both Cloud Run services to Google Cloud using Terraform automation or the legacy gcloud-based helpers.

## Quick Deployment (Terraform)

Use the Terraform automation for a streamlined, reproducible setup with optimized build performance:

```bash
# 1) Seed the unified secret locally
cat > /tmp/pklnd-secret.json <<'JSON'
{"google_client_id":"your-client-id","google_client_secret":"your-client-secret","ai_studio_api_key":""}
JSON

# 2) Provision infrastructure (APIs, Artifact Registry, service accounts, Firestore, storage, and the unified secret)
PROJECT_ID=your-project APP_SECRET_FILE=/tmp/pklnd-secret.json ./scripts/terraform/apply_infrastructure.sh

# 3) Build and deploy both Cloud Run services
PROJECT_ID=your-project ./scripts/terraform/deploy_services.sh
```

The deployment process is optimized for speed and cost:
- Parallel image builds reducing total build time by ~50%
- Docker BuildKit with registry caching reducing rebuild time by ~60–80%
- Smaller build contexts reducing upload time by ~60–80%
- Higher CPU Cloud Build machines reducing compilation time by ~30–40%
- Automatic cleanup of old artifacts reducing storage costs by ~60–80%

For manual artifact cleanup or to customize retention settings:
```bash
PROJECT_ID=your-project ./scripts/terraform/cleanup_artifacts.sh
```

See [terraform-deployment.md](terraform-deployment.md) for the complete Terraform workflow including state management and prerequisites.

## Test Environment

A separate test environment is available for testing changes without affecting production. It uses isolated resources (separate Firestore database, storage bucket, and Cloud Run services) while optionally sharing the same GCP project.

**Setup commands:**

```bash
# Set project and region
export PROJECT_ID=your-gcp-project-id
export REGION=us-east1

# Create test credentials file
cat > /tmp/pklnd-test-secret.json <<EOF
{
  "google_client_id": "your-test-client-id.apps.googleusercontent.com",
  "google_client_secret": "your-test-client-secret",
  "ai_studio_api_key": ""
}
EOF

# Provision test infrastructure
APP_SECRET_FILE=/tmp/pklnd-test-secret.json \
PROJECT_ID=$PROJECT_ID \
REGION=$REGION \
./scripts/terraform/setup_test_infrastructure.sh

# Deploy services to test environment
PROJECT_ID=$PROJECT_ID \
REGION=$REGION \
ENVIRONMENT=test \
./scripts/terraform/deploy_to_test.sh
```

See the test environment documentation:
- [Prerequisites Guide](test-environment-prerequisites.md) — What's required before setup
- [Test Environment Setup Guide](test-environment-setup.md) — Complete step-by-step setup
- [Quick Reference](test-environment-quick-reference.md) — Common commands and workflows

## Manual Deployment

Select the deployment style you prefer:

- [Deploy the receipt processor with the gcloud CLI](gcp-setup-gcloud.md#deploy-the-receipt-processing-service)
- [Deploy the receipt processor with the Cloud Console](gcp-setup-cloud-console.md#deploy-the-receipt-processing-service)

Both documents describe prerequisites, metadata expectations, status updates, verification steps, and troubleshooting guides for the Gemini-powered pipeline.

## Teardown

Destroy the resources with Terraform when you want a clean slate:

```bash
PROJECT_ID=your-project terraform -chdir=infra/terraform/deployment destroy
PROJECT_ID=your-project terraform -chdir=infra/terraform/infrastructure destroy
```

If you prefer the previous bash-based cleanup workflow, the legacy teardown helper remains available under `scripts/legacy/`.

## Cost Control and Budget Alerts

The application includes an automatic billing alert shutdown feature that prevents unexpected large GCP bills. When monthly budget thresholds are exceeded, both Cloud Run services automatically scale to zero.

- [Budget Alert Setup Guide](setup-budget-alert-handling.md) — Quick setup
- [Billing Alert Automatic Shutdown](billing-alert-shutdown.md) — Complete documentation

## CI/CD

- [GitHub Actions CI/CD Guide](github-actions-ci-cd-guide.md) — Using GitHub Actions as an alternative to Cloud Build
- [GitHub Actions Secrets Setup](github-actions-secrets-setup.md) — Configuring GitHub Secrets and GCP permissions
- [Build Performance Optimizations](build-performance-optimizations.md) — Detailed information about deployment speed improvements and artifact management
- [Cloud Build Cost Analysis](cloud-build-cost-analysis.md) — Cost analysis and budget planning
- [Cost Summary](cloud-build-cost-summary.md) — Summary of cloud build costs
