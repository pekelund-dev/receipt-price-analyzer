# Receipt Analytics Platform

pklnd is a personal receipt archive platform focused on Swedish retailers such as ICA. Upload, store, and organise proof of purchase so every grocery run and household buy is searchable online. Receipts are automatically parsed and categorised using Google Gemini AI.

## Features

- **Receipt ingestion** – Upload PDF or image receipts that land in Google Cloud Storage and are parsed automatically.
- **AI-powered extraction** – Gemini extracts store, date, items, and totals from each receipt.
- **Automatic categorisation** – Store detection and category tagging keep your receipt archive easy to search.
- **Secure accounts** – Email/password sign-in and Google OAuth 2.0, backed by Firestore user profiles.
- **Responsive UI** – Thymeleaf and Bootstrap 5 interface that works on mobile and desktop.
- **Admin dashboard** – Role-based access for managing users, viewing all receipts, and monitoring statistics.

## Architecture

```mermaid
flowchart LR
    subgraph Client
        Browser["Web Browser"]
    end

    subgraph GCP["Google Cloud Project"]
        WebApp["Cloud Run\nWeb App"]
        Processor["Cloud Run\nReceipt Processor"]
        Firestore["Firestore\n(users & receipts)"]
        Storage["Cloud Storage\n(receipt files)"]
        Gemini["Vertex AI\nGemini"]
    end

    Browser -->|HTTPS| WebApp
    WebApp -->|Signed upload URL| Storage
    WebApp -->|Query| Firestore
    Storage -->|Finalize event| Processor
    Processor -->|Download| Storage
    Processor -->|Extract| Gemini
    Processor -->|Persist| Firestore
```

See [docs/system-architecture-diagrams.md](docs/system-architecture-diagrams.md) for detailed topology and sequence diagrams.

## Tech Stack

| Layer | Technology |
| --- | --- |
| Backend | Spring Boot 3, Java 21, Spring Security, Spring Modulith |
| AI / ML | Google Gemini via Vertex AI or AI Studio |
| Cloud | Google Cloud Run, Firestore, Cloud Storage, Secret Manager |
| Infrastructure | Terraform, Cloud Build, Artifact Registry |
| Frontend | Thymeleaf, Bootstrap 5, Vite |
| CI/CD | GitHub Actions |

## Getting Started

```bash
# Source the environment setup script and start the app
source setup-env.sh
./mvnw -Pinclude-web -pl web -am spring-boot:run
```

Navigate to <http://localhost:8080>. See [docs/development.md](docs/development.md) for full setup instructions including local Docker Compose, manual configuration, and the frontend asset pipeline.

## Documentation

| Document | Description |
| --- | --- |
| [Development Guide](docs/development.md) | Local setup, building, testing, release process |
| [Deployment Guide](docs/deployment.md) | Cloud deployment, Terraform, CI/CD, cost control |
| [Infrastructure Guide](docs/infrastructure.md) | Firestore, Cloud Storage, OAuth, service accounts |
| [Architecture Diagrams](docs/system-architecture-diagrams.md) | Detailed topology and sequence diagrams |
| [Terraform Deployment](docs/terraform-deployment.md) | Full Terraform workflow reference |
| [Local Development](docs/local-development.md) | Docker Compose stack with Firestore emulator |
| [Versioning](docs/versioning.md) | Versioning strategy for Maven artifacts and container images |

## Motivation

This project exists to make it easy to maintain a personal receipt archive for Swedish grocery and household shopping. It also serves as a practical exploration of Spring Boot, Google Cloud, and AI-powered document extraction.

## License

This project is provided as a starter template and may be adapted to suit your needs.
