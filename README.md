# Towing and Roadside Assistance Smart Contract System

A comprehensive blockchain-based system for coordinating towing and roadside assistance services using Clarity smart contracts on the Stacks blockchain.

## Overview

This system provides a complete solution for managing towing and roadside assistance operations, including:

- **Service Provider Registration** - Onboard and manage towing companies and roadside assistance providers
- **Intelligent Dispatch** - Match service requests with available providers based on location and capabilities
- **Real-time Location Tracking** - Monitor provider and customer locations with geofencing capabilities
- **Dynamic Pricing** - Calculate fair pricing based on distance, urgency, demand, and market conditions
- **Insurance Integration** - Handle insurance claims and coverage verification seamlessly

## Architecture

The system consists of five interconnected smart contracts:

### 1. Service Registry (`service-registry.clar`)
Manages the registration and verification of service providers.

**Key Features:**
- Provider registration with service capabilities
- Location and availability management
- Rating and performance tracking
- Registration fee handling

**Main Functions:**
- `register-provider` - Register new service provider
- `update-availability` - Update provider availability status
- `update-location` - Update provider location
- `get-provider` - Retrieve provider information

### 2. Dispatch Manager (`dispatch-manager.clar`)
Handles service requests and coordinates assignments between customers and providers.

**Key Features:**
- Service request creation and management
- Provider assignment and acceptance workflow
- Request status tracking (pending → assigned → in-progress → completed)
- Cancellation handling

**Main Functions:**
- `create-request` - Create new service request
- `assign-request` - Assign request to provider
- `accept-request` - Provider accepts assignment
- `start-service` - Begin service execution
- `complete-service` - Mark service as completed

### 3. Location Tracker (`location-tracker.clar`)
Manages real-time location updates and geofencing capabilities.

**Key Features:**
- Real-time location tracking for providers and customers
- Location history storage
- Geofence creation and monitoring
- Distance calculations
- Alert system for geofence entry/exit

**Main Functions:**
- `update-location` - Update entity location
- `create-geofence` - Create geographical boundaries
- `record-geofence-alert` - Log geofence events
- `calculate-distance` - Compute distance between points

### 4. Pricing Engine (`pricing-engine.clar`)
Implements dynamic pricing based on multiple factors.

**Key Features:**
- Service-specific base pricing (towing vs roadside assistance)
- Distance-based cost calculation
- Urgency multipliers
- Surge pricing during high demand
- Peak hours pricing
- Regional demand/supply adjustments
- Minimum/maximum price constraints

**Main Functions:**
- `calculate-price` - Calculate final service price
- `estimate-price` - Get price estimate without storing
- `update-surge-multiplier` - Adjust surge pricing
- `update-regional-pricing` - Set regional demand/supply levels

### 5. Insurance Coordinator (`insurance-coordinator.clar`)
Manages insurance policies, claims, and payouts.

**Key Features:**
- Multiple coverage tiers (Basic, Premium, Comprehensive)
- Policy purchase and management
- Claims filing and review process
- Automated payout processing
- Document upload and verification
- Coverage validation

**Main Functions:**
- `purchase-policy` - Buy insurance coverage
- `file-claim` - Submit insurance claim
- `review-claim` - Admin claim review
- `process-payment` - Execute claim payout
- `upload-document` - Attach claim documentation

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) - For running tests
- [Stacks Wallet](https://www.hiro.so/wallet) - For interacting with contracts

### Installation

1. Clone the repository:
   \`\`\`bash
   git clone <repository-url>
   cd towing-assistance-contracts
   \`\`\`

2. Install dependencies:
   \`\`\`bash
   npm install
   \`\`\`

3. Check contract syntax:
   \`\`\`bash
   clarinet check
   \`\`\`

### Testing

Run the comprehensive test suite:

\`\`\`bash
# Run all tests
npm test

# Run tests in watch mode
npm run test:watch

# Run tests with coverage
npm run test:coverage

# Run Clarinet tests
clarinet test
\`\`\`

### Deployment

1. Configure your deployment settings in `Clarinet.toml`
2. Deploy to testnet:
   \`\`\`bash
   clarinet deploy --testnet
   \`\`\`

3. Deploy to mainnet:
   \`\`\`bash
   clarinet deploy --mainnet
   \`\`\`

## Usage Examples

### Register a Service Provider

```clarity
(contract-call? .service-registry register-provider
  "Quick Tow Services"
  (list "towing" "roadside")
  40748817    ;; latitude (scaled)
  -73985428   ;; longitude (scaled)
  u50000      ;; service radius
  u3          ;; max concurrent jobs
)
