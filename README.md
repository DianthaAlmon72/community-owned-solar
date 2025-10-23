# Community Owned Solar

A decentralized platform that enables communities to collectively own and benefit from solar installations through blockchain-based fractional ownership and transparent energy distribution.

## Overview

The Community Owned Solar platform empowers residents to participate in renewable energy generation through fractional ownership of solar installations. By leveraging smart contracts on the Stacks blockchain, the system provides transparent tracking of energy production, fair distribution of electricity credits, and automated management of maintenance costs.

## Key Features

### Fractional Ownership
- Community members can purchase ownership shares in solar installations
- Ownership percentages determine energy benefit allocation
- Transparent tracking of all ownership stakes
- Secure transfer of ownership shares between community members

### Energy Production Tracking
- Real-time monitoring of solar energy generation
- Historical production data storage
- Performance metrics for each installation
- Grid-tie management and integration

### Benefit Distribution
- Automatic distribution of electricity credits based on ownership shares
- Net metering credit allocation
- Renewable Energy Certificate (REC) management
- Revenue sharing from excess energy sales

### Cost Management
- Transparent maintenance cost tracking
- Fair distribution of operational expenses among owners
- Automated payment collection and distribution
- Installation upgrade funding mechanisms

## Smart Contracts

### solar-ownership
Manages the fractional ownership structure of community solar installations. This contract handles:
- Ownership share registration and transfers
- Energy production recording and tracking
- Maintenance cost allocation
- Owner benefit calculations

### energy-distribution
Handles the distribution of solar energy benefits to community members. This contract manages:
- Net metering credit distribution
- Excess energy sales and revenue allocation
- Renewable Energy Certificate (REC) distribution
- Fair allocation algorithms based on ownership percentages

## Technical Architecture

The platform is built on the Stacks blockchain using Clarity smart contracts, ensuring:
- **Transparency**: All transactions and energy data are publicly verifiable
- **Security**: Immutable ownership records protected by blockchain consensus
- **Decentralization**: No single point of control or failure
- **Efficiency**: Automated distribution reduces administrative overhead

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/DianthaAlmon72/community-owned-solar.git
cd community-owned-solar

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Development

```bash
# Start Clarinet console
clarinet console

# Deploy contracts locally
clarinet integrate
```

## Use Cases

### Residential Communities
Apartment complexes and housing developments can pool resources to install and benefit from shared solar arrays.

### Rural Cooperatives
Remote communities can collaborate on solar installations, reducing individual costs while maximizing renewable energy adoption.

### Municipal Programs
Local governments can facilitate community solar programs, helping residents access clean energy regardless of roof suitability.

## Benefits

- **Financial**: Lower energy costs and potential revenue from excess generation
- **Environmental**: Reduced carbon footprint and support for renewable energy
- **Social**: Strengthened community bonds through collective ownership
- **Accessibility**: Solar energy access without requiring suitable roof space

## Roadmap

- [x] Core ownership and distribution contracts
- [ ] Web-based dashboard for owners
- [ ] Mobile app for energy monitoring
- [ ] Integration with utility company APIs
- [ ] Automated IoT sensor data ingestion
- [ ] Multi-installation portfolio management

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.

## License

MIT License - See LICENSE file for details

## Contact

For questions or support, please open an issue on GitHub.

## Acknowledgments

Built with Clarity on the Stacks blockchain, enabling transparent and secure community solar ownership.
