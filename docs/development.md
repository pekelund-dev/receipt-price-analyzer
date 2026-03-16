# Development Guide

This guide covers everything you need to get the application running locally and contribute to the codebase.

## Prerequisites

- Java 21
- Maven (use the included `./mvnw` wrapper)
- Node.js (for the frontend asset pipeline)
- A Google Cloud project with billing enabled (or use the local Docker Compose stack)

## Quick Setup with Environment Script

For the fastest setup, use the provided environment script that configures all necessary Google Cloud settings and then run the web module directly. Activate the `include-web` Maven profile whenever you build or run the web module:

```bash
# Source the environment setup script
source setup-env.sh

# Start the application
./mvnw -Pinclude-web -pl web -am spring-boot:run
```

The `setup-env.sh` script automatically configures:
- Google Cloud authentication
- Firestore database connection
- Google Cloud Storage bucket access
- OAuth2 credentials
- Receipt processor service environment variables

## Manual Setup

1. Ensure you have Java 21 available in your environment.
2. Configure Google OAuth 2.0 credentials by exporting the variables before running the app:

   ```bash
   export GOOGLE_CLIENT_ID=your-google-client-id
   export GOOGLE_CLIENT_SECRET=your-google-client-secret
   ```

   > ℹ️ Google sign-in is enabled by activating the `oauth` Spring profile. When these variables are present the helper scripts
   > automatically append `oauth` to `SPRING_PROFILES_ACTIVE`. For manual runs add `SPRING_PROFILES_ACTIVE=local,oauth` (or
   > `prod,oauth` in production).

   Prefer the Terraform-based pipeline described in [terraform-deployment.md](terraform-deployment.md) when targeting Google Cloud.
   The earlier bash helpers are still available under `scripts/legacy/` if you need to compare behaviour with the previous gcloud-driven flow.

3. Configure Firestore if you want to enable user self-registration (see [infrastructure.md](infrastructure.md#firestore-configuration)).
4. (Optional) Configure Google Cloud Storage to enable the receipts upload page (see [infrastructure.md](infrastructure.md#google-cloud-storage-configuration)).
5. Build and run the web application module (remember to enable the `include-web` profile):

   ```bash
   ./mvnw -Pinclude-web -pl web -am spring-boot:run
   ```

6. Navigate to <http://localhost:8080> to explore the experience.

## Local Development Without Google Cloud

See [local-development.md](local-development.md) for a complete guide on running the full stack locally using Docker Compose with a Firestore emulator.

## Frontend Asset Pipeline

The web module ships with a small Vite build that bundles and versions the JavaScript and CSS assets referenced by the Thymeleaf templates. Install the Node dependencies and build the assets before running a production build:

```bash
cd web
npm install
npm run build
```

To validate frontend code quality locally:

```bash
npm run lint
```

## Building and Testing

Use Maven's wrapper scripts to build and test:

```bash
# Build the full project
./mvnw verify

# Run only the web module tests
./mvnw -Pinclude-web -pl web -am test

# Run only the receipt-parser tests
./mvnw -pl receipt-parser -am test
```

### Spring Modulith verification

Both Spring Boot applications enable [Spring Modulith](https://docs.spring.io/spring-modulith/reference/) to enforce architectural boundaries. Run the targeted tests to ensure module constraints stay intact:

```bash
# Core module
./mvnw -pl core test -Dtest=ModularityVerificationTests

# Web application modules
./mvnw -Pinclude-web -pl web -am test -Dtest=ModularityVerificationTests

# Receipt processor modules
./mvnw -pl receipt-parser -am test -Dtest=ModularityVerificationTests
```

## Local Smoke Testing the Receipt Processor

You can exercise the Cloud Run receipt processor service locally without deploying to Google Cloud:

1. Export credentials for Cloud Storage, Firestore, and your Gemini provider. If you have a Google AI Studio key, set `AI_STUDIO_API_KEY` (and optionally `GOOGLE_AI_GEMINI_MODEL`).
2. Start the service on a local port:

   ```bash
   ./mvnw -pl receipt-parser -am spring-boot:run
   ```

3. Upload a PDF to your receipts bucket:

   ```bash
   gsutil cp test-receipt.pdf gs://your-receipts-bucket/receipts/sample-receipt.pdf
   ```

4. Send a Cloud Storage finalize event to the locally running service:

   ```bash
   curl -X POST -H "Content-Type: application/json" \
     --data-binary @docs/sample-storage-event.json \
     http://localhost:8080/events/storage
   ```

Update `docs/sample-storage-event.json` with the bucket and object key you uploaded.

### Ad-hoc Parsing REST API

The receipt processor also exposes an HTTP API for on-demand parsing without persisting results:

```bash
# List supported parser identifiers (hybrid, legacy, gemini)
curl http://localhost:8080/api/parsers | jq

# Upload a PDF using one of the parser ids returned above
curl -F "file=@test-receipt.pdf" \
     http://localhost:8080/api/parsers/hybrid/parse | jq
```

### Local Parsing Test Server (No Cloud Dependencies)

When you only need to validate how the legacy PDF parser interprets a document, start the lightweight test server profile. No Firestore, Cloud Storage, or Vertex AI credentials are required:

```bash
./mvnw -pl receipt-parser -am spring-boot:run \
    -Dspring-boot.run.profiles=local-receipt-test
```

Then submit a PDF:

```bash
curl -F "file=@test-receipt.pdf" http://localhost:8080/local-receipts/parse | jq
```

## Fallback Credentials

When Firestore integration is disabled, the application falls back to an in-memory user store. Configure explicit credentials for local testing by defining `firestore.fallback-users` entries in `web/src/main/resources/application.yml` (or through environment variables):

```yaml
firestore:
  fallback-users:
    - username: ${FIRESTORE_FALLBACK_ADMIN_USERNAME:}
      password: ${FIRESTORE_FALLBACK_ADMIN_PASSWORD:}
      roles:
        - ROLE_ADMIN
        - ROLE_USER
    - username: ${FIRESTORE_FALLBACK_USER_USERNAME:}
      password: ${FIRESTORE_FALLBACK_USER_PASSWORD:}
      roles:
        - ROLE_USER
```

Each configured password is encoded with the active `PasswordEncoder` on startup. Store only plaintext secrets in development configuration files and provide them securely through environment variables in production.

## Release Process

Releases follow semantic versioning (`MAJOR.MINOR.PATCH`) and are tagged in Git. To cut a release:

1. Decide the next version number (e.g. `1.2.0`).
2. Update module versions in `pom.xml` and any documentation references.
3. Commit the version bump: `chore(release): 1.2.0`
4. Tag and push:

   ```bash
   git tag -a v1.2.0 -m "Release 1.2.0"
   git push origin main --tags
   ```

See [versioning.md](versioning.md) for more details on the versioning strategy.

## Project Structure

- `core` – Shared storage services and configuration reused by both the web and receipt-parser modules.
- `web` – Spring MVC application with security, Firestore integration, templates, and static assets.
- `receipt-parser` – Cloud Run receipt processor that extracts receipts with Gemini and persists the output.
- `local` – Docker Compose setup for running the full stack locally.
- `infra` – Terraform configurations for provisioning and deploying to Google Cloud.
- `scripts` – Helper scripts for setup, deployment, and maintenance.
- `docs` – Project documentation.
