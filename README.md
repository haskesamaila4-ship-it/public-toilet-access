
A blockchain-based solution for managing public restroom access through cryptocurrency micropayments. This system allows facility owners to monetize public restrooms while providing users with a seamless, QR code-based payment and access verification mechanism.

## Overview

This smart contract manages the entire lifecycle of public toilet facility operations, including:

- Facility registration and management
- QR code-based payment processing
- Access token generation and verification
- Revenue tracking and withdrawal
- Usage statistics and analytics
- Maintenance scheduling and notifications
- Pricing flexibility for different facility types

## Key Features

### For Facility Owners
- Register and manage multiple toilet facilities
- Set custom pricing per facility
- Track revenue in real-time
- Withdraw earnings securely
- Monitor usage patterns
- Schedule maintenance windows
- Deactivate facilities when needed

### For Users
- Quick payment via wallet-connected QR codes
- Instant access token generation
- Time-limited access (configurable per facility)
- Payment history tracking
- Transparent pricing

### Security Features
- Owner-only administrative functions
- Access token expiration mechanisms
- Payment verification before access
- Facility-specific access controls
- Revenue protection mechanisms

## Contract Architecture

The contract maintains several key data structures:

1. **Facilities Map**: Stores all registered toilet locations with metadata
2. **Access Tokens**: Manages active access passes with expiration
3. **Revenue Tracking**: Monitors earnings per facility
4. **Usage Statistics**: Tracks facility utilization metrics
5. **Maintenance Records**: Logs maintenance scheduling

## How It Works

1. **Facility Registration**: Owners register their toilet facilities with location, pricing, and capacity details
2. **Payment Processing**: Users scan QR codes and pay the required amount
3. **Access Generation**: Upon successful payment, a time-limited access token is created
4. **Verification**: Facility sensors/staff verify the token before granting access
5. **Revenue Management**: Owners can withdraw accumulated funds at any time

## Usage

### Registering a Facility
```clarity
(contract-call? .toilet-access register-facility 
  "Downtown Station - Platform 1" 
  u1000000 
  u15)
```

### Making a Payment
```clarity
(contract-call? .toilet-access purchase-access u1 u1000000)
```

### Verifying Access
```clarity
(contract-call? .toilet-access verify-access u1 tx-sender)
```

### Withdrawing Revenue
```clarity
(contract-call? .toilet-access withdraw-revenue u1)
```

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Token Standard**: STX (native)
- **Access Duration**: Configurable (default 15 minutes)
- **Payment Model**: Pay-per-use

## Benefits

### Economic
- Monetize public infrastructure
- Reduce maintenance costs through predictable revenue
- Create new income streams for property owners

### Social
- Maintain cleaner facilities through funding
- Reduce vandalism via access control
- Provide affordable access to essential services

### Technical
- Immutable transaction records
- Transparent pricing mechanisms
- Automated revenue distribution
- Real-time facility status updates

## Future Enhancements

- Multi-token support (different cryptocurrencies)
- Subscription models for frequent users
- Dynamic pricing based on demand
- Integration with mapping applications
- Loyalty rewards program
- Emergency access protocols

## Development

This project uses Clarinet for development and testing.

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Testing
```bash
clarinet check
clarinet test
```

## License

This smart contract is provided as-is for demonstration purposes.
