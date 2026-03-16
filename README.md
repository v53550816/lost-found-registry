
## Overview

The Lost & Found Registry smart contract provides a decentralized platform where users can report lost items, register found items, claim ownership, and track the entire lifecycle of lost property on the blockchain. The system ensures transparency, immutability, and secure verification of ownership through multiple validation mechanisms.

## Core Features

### Item Registration
- Register lost items with detailed descriptions, location data, and timestamps
- Register found items with identifying characteristics and finder information
- Automatic unique ID generation for each registered item
- Status tracking throughout the item lifecycle

### Ownership Verification
- Multi-factor verification system combining cryptographic proofs and descriptive matches
- Claim submission with supporting evidence
- Challenge mechanism for disputed claims
- Reward system for honest finders

### Status Management
- Track items through states: lost, found, claimed, verified, disputed, resolved
- Time-based automatic state transitions
- Comprehensive item history logging

### Reward System
- Configurable reward amounts for item returns
- Escrow mechanism for secure reward distribution
- Automatic reward release upon successful claim verification
- Penalty system for false claims

## Technical Implementation

### Data Structures
- **Lost Items Map**: Stores all reported lost items with metadata
- **Found Items Map**: Stores all registered found items
- **Claims Map**: Tracks ownership claims and verification status
- **User Statistics**: Maintains reputation scores for users

### Security Features
- Owner-only administrative functions
- Time-locked claim periods
- Cryptographic hash verification
- Multi-signature support for high-value items

## Usage

### Reporting a Lost Item
Call `register-lost-item` with item details, description hash, and optional reward amount.

### Registering a Found Item
Call `register-found-item` with item details and location information.

### Claiming an Item
Submit a claim using `submit-claim` with proof hash and supporting description.

### Verifying Ownership
Contract owner or authorized verifiers can approve claims after validation.

## Configuration

Default parameters can be adjusted by contract owner:
- Minimum claim period: 7 days
- Maximum claim period: 90 days
- Verification threshold: Configurable based on item value
- Reward percentages: Customizable fee structure

## Development

Built with Clarity smart contract language and Clarinet development framework.

### Testing
Run `clarinet check` to validate contract syntax.
Run `clarinet test` to execute test suite.

## License

MIT License
