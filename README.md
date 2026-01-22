# 

Azure Infrastructure as Code (IaC) platform for deploying and managing fleets of virtual machines using Bicep and ARM Templates.

## Overview

VM Fleet Commander is a modular, enterprise-ready infrastructure automation solution that enables:

- **Automated Deployment**: Resource Groups, Virtual Networks, Subnets, NSGs, and Linux VMs
- **Multi-Environment Support**: Separate configurations for dev, test, and production
- **Reusable Modules**: Clean, composable Bicep modules following DRY principles
- **Professional Standards**: Azure Well-Architected Framework alignment

## Project Structure

```
VM Fleet Commander/
├── main.bicep                 # Main orchestration entry point
├── bicep.config.json          # Bicep linter and compiler configuration
│
├── modules/                   # Reusable Bicep modules
│   ├── naming/                # Resource naming conventions
│   ├── resource-group/        # Resource Group deployment
│   ├── network/               # VNet and Subnet modules
│   ├── security/              # NSG and security rules
│   └── compute/               # NICs, VMs, Fleet deployment
│
├── environments/              # Environment-specific parameters
│   ├── dev.bicepparam         # Development environment
│   ├── test.bicepparam        # Testing environment
│   └── prod.bicepparam        # Production environment
│
├── scripts/                   # Deployment automation
│   ├── deploy.sh              # Main deployment script
│   ├── validate.sh            # Pre-deployment validation
│   └── destroy.sh             # Resource cleanup
│
├── study/                     # Learning documentation
├── docs/                      # Project documentation
└── tests/                     # Validation and testing
```

## Prerequisites

- [Azure CLI](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli) (v2.50+)
- [Bicep CLI](https://docs.microsoft.com/en-us/azure/azure-resource-manager/bicep/install) (v0.22+)
- Azure Subscription with Contributor access
- Bash shell (Linux, macOS, WSL, or Git Bash)

## Quick Start

### 1. Authenticate with Azure

```bash
az login
az account set --subscription "<subscription-id>"
```

### 2. Validate Templates

```bash
./scripts/validate.sh dev
```

### 3. Deploy Infrastructure

```bash
./scripts/deploy.sh dev
```

### 4. Clean Up Resources

```bash
./scripts/destroy.sh dev
```

## Environments

| Environment | Purpose | VM Size | VM Count |
|-------------|---------|---------|----------|
| `dev` | Development and testing | Standard_B1s | 1 |
| `test` | Integration testing | Standard_B2s | 2 |
| `prod` | Production workloads | Standard_D2s_v3 | 3+ |

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    Azure Subscription                    │
├─────────────────────────────────────────────────────────┤
│  ┌─────────────────────────────────────────────────┐    │
│  │              Resource Group                      │    │
│  │  ┌─────────────────────────────────────────┐    │    │
│  │  │           Virtual Network                │    │    │
│  │  │  ┌─────────────┐  ┌─────────────┐       │    │    │
│  │  │  │   Subnet    │  │   Subnet    │       │    │    │
│  │  │  │   (web)     │  │   (app)     │       │    │    │
│  │  │  │    + NSG    │  │    + NSG    │       │    │    │
│  │  │  └──────┬──────┘  └──────┬──────┘       │    │    │
│  │  │         │                │              │    │    │
│  │  │    ┌────┴────┐      ┌────┴────┐        │    │    │
│  │  │    │  VM 01  │      │  VM 02  │ ...    │    │    │
│  │  │    └─────────┘      └─────────┘        │    │    │
│  │  └─────────────────────────────────────────┘    │    │
│  └─────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────┘


## References

- [Azure Well-Architected Framework](https://docs.microsoft.com/en-us/azure/architecture/framework/)
- [Bicep Documentation](https://docs.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [Cloud Adoption Framework](https://docs.microsoft.com/en-us/azure/cloud-adoption-framework/)

## License

MIT License - See [LICENSE](LICENSE) for details.
