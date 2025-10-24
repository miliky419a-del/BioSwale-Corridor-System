# BioSwale Corridor System

A blockchain-based monitoring and incentive system for linear bioswale networks that treat stormwater runoff while creating wildlife corridors.

## Overview

The BioSwale Corridor System leverages blockchain technology to track, verify, and reward environmental outcomes from bioswale infrastructure. These linear green infrastructure elements serve dual purposes: treating stormwater runoff by filtering pollutants and sediments, while simultaneously providing habitat connectivity for pollinators and wildlife moving through urban and suburban landscapes.

## System Architecture

This system consists of five interconnected smart contracts that work together to create a comprehensive bioswale corridor management platform:

### 1. Corridor Registry
Maps and tracks individual bioswale segments across the network, recording:
- Geographic location and segment connectivity
- Vegetation types and native plant species composition
- Connectivity zones linking wildlife habitat patches
- Ownership and stewardship responsibilities

### 2. Hydrology Oracle
Integrates real-world sensor data to monitor water treatment performance:
- Flow rate measurements from embedded sensors
- Water quality testing results (nutrients, sediments, contaminants)
- Treatment effectiveness metrics
- Rainfall event tracking and runoff volumes

### 3. Biodiversity Metrics
Tracks ecological outcomes and wildlife utilization:
- Pollinator activity levels (bee, butterfly, and other beneficial insect visits)
- Wildlife movement patterns through corridor segments
- Species diversity indices
- Habitat quality assessments

### 4. Treatment Credits
Issues tradeable environmental credits based on verified performance:
- Nutrient removal credits (nitrogen, phosphorus)
- Sediment capture credits
- Stormwater volume treated
- Compliance with regulatory requirements

### 5. Habitat Stewardship
Rewards community engagement and maintenance activities:
- Native plant installation and care
- Invasive species removal efforts
- Volunteer hours and community participation
- Educational program involvement

## Key Features

- **Transparent Monitoring**: All environmental data and performance metrics recorded on-chain
- **Automated Verification**: Smart contracts validate treatment outcomes and habitat quality
- **Incentive Mechanisms**: Reward systems for maintenance, stewardship, and performance
- **Credit Trading**: Enables markets for verified environmental benefits
- **Community Engagement**: Gamification and rewards for volunteer participation
- **Regulatory Compliance**: Auditable records for stormwater permits and environmental regulations

## Use Cases

1. **Municipal Stormwater Management**: Cities can track performance across distributed bioswale networks
2. **Regulatory Compliance**: Automated reporting for NPDES permits and water quality standards
3. **Carbon and Nutrient Markets**: Generate tradeable credits from verified environmental outcomes
4. **Community Engagement**: Neighborhood groups can earn rewards for bioswale stewardship
5. **Habitat Conservation**: Wildlife agencies can monitor corridor connectivity and species movement

## Technology Stack

- **Blockchain**: Stacks blockchain for smart contract deployment
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet

## Getting Started

### Prerequisites

- Clarinet installed ([Installation Guide](https://docs.hiro.so/clarinet/installation))
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/miliky419a-del/BioSwale-Corridor-System.git

# Navigate to project directory
cd BioSwale-Corridor-System

# Install dependencies
npm install

# Check contracts
clarinet check
```

### Running Tests

```bash
# Run all tests
npm test

# Run specific test file
npm test -- tests/corridor-registry.test.ts
```

## Contract Deployment

The system is designed for deployment on the Stacks blockchain:

1. **Devnet Testing**: Use Clarinet console for local testing
2. **Testnet Deployment**: Deploy to Stacks testnet for integration testing
3. **Mainnet Production**: Final deployment for production use

## Contributing

Contributions are welcome! Please feel free to submit issues, fork the repository, and create pull requests for any improvements.

## License

MIT License

## Contact

For questions or collaboration opportunities, please open an issue on GitHub.

## Acknowledgments

This project aims to bridge blockchain technology with real-world environmental infrastructure, creating transparent and incentive-aligned systems for sustainable urban development.
