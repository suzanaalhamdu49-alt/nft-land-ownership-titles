A blockchain-based system that digitizes verified land ownership records into secure, transferable non-fungible tokens on the Stacks blockchain.

## Overview

This smart contract enables the conversion of traditional land ownership certificates into digital NFTs, providing a transparent, immutable, and efficient method for managing property titles. Each land parcel becomes a unique digital asset that can be transferred, verified, and tracked on the blockchain.

## Core Features

### Land Title Registration
- Register verified land parcels with comprehensive metadata
- Store GPS coordinates, plot dimensions, and legal identifiers
- Assign unique token IDs to each property
- Record initial ownership details and registration timestamps

### Ownership Management
- Transfer land titles securely between parties
- Maintain complete ownership history for each parcel
- Verify current ownership instantly
- Update owner contact information and metadata

### Verification System
- Track verification status of land titles
- Record government authority approvals
- Store verification timestamps and authority details
- Query verification history for transparency

### Administrative Controls
- Contract owner manages verifier permissions
- Designated verifiers can authenticate land records
- Emergency pause functionality for security
- Fee collection mechanism for registrations

## Technical Specifications

**Blockchain**: Stacks (Clarity Smart Contract)  
**Token Standard**: SIP-009 NFT compatible structure  
**Data Storage**: On-chain metadata with GPS coordinates  
**Access Control**: Role-based (Owner, Verifiers, Users)

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity language

### Installation

```bash
clarinet check
clarinet test
```

### Running Tests

```bash
npm test
```

## Contract Functions

### Public Functions

**register-land-title**  
Register a new land parcel with GPS coordinates, dimensions, legal ID, and location details.

**transfer-title**  
Transfer ownership of a land title to a new owner with verification checks.

**update-metadata**  
Update non-critical metadata like contact information or description.

**verify-title**  
Authorized verifier marks a land title as verified with authority details.

### Read-Only Functions

**get-land-details**  
Retrieve complete information about a specific land parcel.

**get-current-owner**  
Query the current owner of a land title by token ID.

**get-verification-status**  
Check if a land title has been verified and by whom.

**get-ownership-history**  
Access complete ownership transfer history for a parcel.

## Data Structure

Each land title NFT contains:
- Unique token ID
- GPS coordinates (latitude/longitude)
- Plot dimensions (length/width in square meters)
- Legal identification number
- Physical location description
- Current and previous owners
- Verification status and details
- Registration and transfer timestamps

## Security Features

- Only verified land parcels can be registered
- Ownership transfer requires current owner authorization
- Verifier role restricted to authorized addresses
- Contract pause mechanism for emergency situations
- Immutable ownership history prevents tampering

## Use Cases

1. **Property Sales**: Streamline real estate transactions with instant title transfers
2. **Government Records**: Digitize national land registries for transparency
3. **Inheritance**: Simplify property transfer between family members
4. **Land Disputes**: Provide immutable proof of ownership history
5. **Investment**: Enable fractional ownership and land-backed securities

## License

MIT License

## Contributing

Contributions are welcome. Please ensure all contracts pass `clarinet check` before submitting.

## Contact

For questions or support, please open an issue in the repository.
