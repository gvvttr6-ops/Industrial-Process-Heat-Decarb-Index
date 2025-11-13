# Industrial Process Heat Decarb Index

A blockchain-based decarbonization tracking system for industrial process heat electrification and efficiency improvements.

## Overview

The Industrial Process Heat Decarb Index provides a transparent, verifiable framework for measuring and incentivizing the decarbonization of industrial process heat through electrification and efficiency gains. This system enables accurate tracking of carbon displacement and the issuance of verified decarbonization credits.

## System Architecture

This project consists of three core smart contracts that work together to create a comprehensive decarbonization measurement and incentive system:

### 1. Process Metering Contract
Tracks and validates industrial process heat measurements including:
- Steam flow meters
- Hot water consumption meters  
- Fuel flow monitoring
- Data validation and timestamping
- Equipment calibration records

### 2. Carbon Accounting Contract
Calculates carbon emissions reductions through:
- **Scope 1 Displacement**: Tracks reduction in direct fossil fuel combustion
- **Scope 2 Time-Matching**: Matches electricity consumption with grid carbon intensity data
- Baseline establishment and comparison
- Additionality verification
- Real-time carbon intensity tracking

### 3. Credit Issuance Contract
Manages the minting and tracking of verified decarbonization credits:
- Issues credits per metric ton CO2 equivalent (tCO2e) reduced
- Ensures credits are backed by verified meter data
- Prevents double-counting
- Maintains credit registry and ownership records
- Enables transparent audit trails

## Key Features

- **Metered Verification**: All credits backed by validated meter data
- **Transparent Accounting**: Immutable blockchain records of all measurements and credits
- **Time-Matching**: Electricity carbon intensity matched to actual consumption time
- **Additionality**: Credits only issued for verified emissions reductions beyond baseline
- **No Double-Counting**: Smart contract logic prevents duplicate credit issuance

## Use Cases

- Industrial facilities electrifying process heat systems
- Steam generation electrification projects
- Industrial heat pump installations
- Process efficiency improvement verification
- Corporate carbon reduction goal tracking
- Voluntary carbon credit markets

## Technology Stack

- **Blockchain**: Stacks blockchain
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/gvvttr6-ops/Industrial-Process-Heat-Decarb-Index.git

# Navigate to project directory
cd Industrial-Process-Heat-Decarb-Index

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Contract Deployment

Contracts are designed to be deployed on the Stacks blockchain in the following order:
1. process-metering
2. carbon-accounting
3. credit-issuance

## Testing

```bash
# Run all tests
npm test

# Check contract syntax
clarinet check

# Run Clarinet console for interactive testing
clarinet console
```

## Contributing

Contributions are welcome! Please ensure:
- All contracts pass `clarinet check`
- Tests are included for new features
- Code follows existing style conventions
- Documentation is updated

## License

MIT License - See LICENSE file for details

## Contact

For questions or collaboration opportunities, please open an issue on GitHub.

## Acknowledgments

Built with Clarinet and deployed on Stacks blockchain infrastructure.
