# Infrastructure Guide

This guide covers the Google Cloud infrastructure used by the application, including Firestore, Cloud Storage, service accounts, and OAuth configuration.

## Overview

The application runs as two Cloud Run services backed by Google Cloud infrastructure:

| Component | Description |
| --- | --- |
| Cloud Run (web) | Spring MVC web application with UI and receipt dashboard |
| Cloud Run (receipt-parser) | Receipt ingestion and Gemini-powered extraction service |
| Firestore | User profiles and parsed receipt documents |
| Cloud Storage | Receipt file uploads (PDF/images) |
| Secret Manager | Unified secret for storing OAuth credentials and API keys |
| Artifact Registry | Container image repository for both services |
| Vertex AI / AI Studio | Gemini API for structured receipt data extraction |

See [system-architecture-diagrams.md](system-architecture-diagrams.md) for detailed topology and sequence diagrams.

## Firestore Configuration

Firestore stores user profiles and receipt parsing output.

- [Firestore configuration with the gcloud CLI](gcp-setup-gcloud.md#configure-firestore-via-gcloud)
- [Firestore configuration with the Cloud Console](gcp-setup-cloud-console.md#configure-firestore-in-the-console)
- [Local development without Google Cloud](local-development.md)

### Key Environment Variables

Use the `FIRESTORE_DATABASE_ID` environment variable to point the app at the Firestore database you provisioned (falls back to `FIRESTORE_DATABASE_NAME` when unset). Terraform defaults to a named database `receipts-db`; set the variable to `(default)` if you kept the primary database id.

For admin-triggered backups and restores, configure `FIRESTORE_BACKUP_BUCKET` (and optionally `FIRESTORE_BACKUP_PREFIX`) to point at a Cloud Storage bucket dedicated to Firestore exports.

Tag summary caching defaults to the `tagSummaries`/`tagSummaryMeta` collections; override with `FIRESTORE_TAG_SUMMARIES_COLLECTION` and `FIRESTORE_TAG_SUMMARY_META_COLLECTION` if you need custom names.

### Credentials

> 💡 When deploying to Cloud Run or any other Google-managed runtime, leave `FIRESTORE_CREDENTIALS` unset — the service account attached to the workload authenticates automatically via Application Default Credentials. Only download JSON keys for local development or third-party hosting.

If you already generated service-account keys, keep the JSON files outside of the repository (for example `~/.config/pklnd/`). Point `FIRESTORE_CREDENTIALS_FILE` and/or `GOOGLE_OAUTH_CREDENTIALS_FILE` at those files and source the helper to populate the runtime environment:

```bash
export FIRESTORE_CREDENTIALS_FILE="$HOME/.config/pklnd/firestore.json"
export GOOGLE_OAUTH_CREDENTIALS_FILE="$HOME/.config/pklnd/oauth-client.json"
source ./scripts/legacy/load_local_secrets.sh
```

### Additional Firestore Documentation

- [Firestore indexes](firestore-indexes.md)
- [Backup and retention strategy](backup-retention.md)
- [Firestore migrations](firestore-migrations.md)
- [Observability dashboards](observability-dashboards.md)

## Google Cloud Storage Configuration

The receipts workspace reads from and writes to a private Cloud Storage bucket.

- [Storage configuration with the gcloud CLI](gcp-setup-gcloud.md#configure-cloud-storage-via-gcloud)
- [Storage configuration with the Cloud Console](gcp-setup-cloud-console.md#configure-cloud-storage-in-the-console)

After completing either path, restart the application and visit <http://localhost:8080/receipts> to upload and view receipt files.

> 💡 When running on Cloud Run or other Google-managed platforms, rely on the runtime service account and leave `GCS_CREDENTIALS` unset. The application falls back to Application Default Credentials if the configured resource is missing, allowing you to keep downloaded JSON keys strictly for local development.

The Cloud Run deployment expects `GCS_BUCKET` (and optionally `GCS_PROJECT_ID`) to be exported before running deployment scripts so uploads are routed to the right bucket.

## Service Account Handling by Environment

- **Cloud Run / Google-managed runtimes** – The deployment script attaches the `cloud-run-runtime` service account directly to the Cloud Run service. Google automatically exchanges that identity for short-lived tokens through [Application Default Credentials](https://cloud.google.com/docs/authentication/provide-credentials-adc). Leave `FIRESTORE_CREDENTIALS` unset; the Firestore client uses the attached service account transparently.
- **Local development / other hosts** – Provide credentials via `FIRESTORE_CREDENTIALS_FILE` and source `./scripts/legacy/load_local_secrets.sh`, or point the application at the Firestore emulator with `scripts/legacy/source_local_env.sh`.
- **Receipt processor Cloud Run service** – The deployment helper provisions a dedicated service account, attaches it to the receipt processor, and grants Firestore, Vertex AI, and Cloud Storage permissions.

## OAuth 2.0 Login

To enable Google sign-in, create OAuth credentials in the Google Cloud Console and configure the `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` environment variables. The default callback URL is `http://localhost:8080/login/oauth2/code/google`.

Google sign-in is enabled by activating the `oauth` Spring profile. When these variables are present the helper scripts automatically append `oauth` to `SPRING_PROFILES_ACTIVE`. For manual runs add `SPRING_PROFILES_ACTIVE=local,oauth` (or `prod,oauth` in production).

## Admin Access

Users granted the `ROLE_ADMIN` authority can toggle between viewing their own receipts and all uploaded receipts. For both password and OAuth sign-ins the application defers to Firestore for role assignments. When a new OAuth user authenticates, a document is created (or updated) in the configured users collection with a default `ROLE_USER` role.

Administrators can open the dashboard and use the **Administrator access** panel to add more admins by entering their email address. The app updates the stored roles immediately, creating a new document when necessary.

If Firestore is disabled, fallback users rely on the roles defined in configuration (see [development.md](development.md#fallback-credentials)).

## Spring Modulith Module Map

Both Spring Boot applications enable [Spring Modulith](https://docs.spring.io/spring-modulith/reference/) to keep architectural boundaries explicit.

| Module | Location | Purpose |
| --- | --- | --- |
| `dev.pekelund.pklnd.web` | `web` | MVC controllers and view adapters for the responsive UI |
| `dev.pekelund.pklnd.firestore` | `web` | Firestore access for users and parsed receipts |
| `dev.pekelund.pklnd.receipts` | `web` | Receipt dashboard orchestration and Cloud Storage integration |
| `dev.pekelund.pklnd.config` | `web` | Cross-cutting configuration shared by the web modules |
| `dev.pekelund.pklnd.receiptparser` | `receipt-parser` | Receipt ingestion, extraction orchestration, and HTTP API surface |
| `dev.pekelund.pklnd.receiptparser.legacy` | `receipt-parser` | Legacy parsing pipeline retained for comparison and fallbacks |
| `dev.pekelund.pklnd.receiptparser.local` | `receipt-parser` | Local developer tooling, including mock controllers and chat models |
| `dev.pekelund.pklnd.storage` | `core` | Cloud Storage integration and abstractions shared across services |
| `dev.pekelund.pklnd.receipts` | `core` | Domain constants consumed by both applications |

## Feature Packaging Plan

The web module will move toward a package-by-feature structure so controllers, templates, and services are grouped by user-facing capability instead of technical layers.

| Routes / responsibilities | Current controller | Proposed package |
| --- | --- | --- |
| `/`, `/home`, `/about` | `HomeController` | `dev.pekelund.pklnd.web.home` |
| `/dashboard`, admin management actions under `/dashboard/admins` | `HomeController` | `dev.pekelund.pklnd.web.dashboard` |
| `/dashboard/statistics/**` | `HomeController` | `dev.pekelund.pklnd.web.statistics` |
| `/login`, `/register` | `HomeController`, `AuthController` | `dev.pekelund.pklnd.web.auth` |
| `/receipts`, `/receipts/search`, `/receipts/**` | `ReceiptController` | `dev.pekelund.pklnd.web.receipts` |
| `/api/categorization/**` | `CategorizationController` | `dev.pekelund.pklnd.web.categorization` |
| `/api/admin/categorization/**` | `CategorizationAdminController` | `dev.pekelund.pklnd.web.admin.categorization` |

## GCP Setup Guides

- [GCP setup with gcloud CLI](gcp-setup-gcloud.md)
- [GCP setup with Cloud Console](gcp-setup-cloud-console.md)
