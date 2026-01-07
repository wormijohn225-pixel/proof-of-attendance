A blockchain-based event attendance verification system that transforms physical event check-ins into verifiable digital collectibles on the Stacks blockchain.

## Overview

This protocol enables event organizers to issue cryptographic proof of attendance to participants. Each attendance record becomes a permanent, verifiable credential stored on-chain, creating an immutable history of event participation.

## Core Features

### Event Management
- Organizers can register events with metadata including name, location, date, and capacity
- Flexible event lifecycle management (active, paused, completed)
- Maximum attendance limits to prevent over-issuance
- Time-bound check-in windows

### Attendance Verification
- Participants receive unique attendance tokens upon check-in
- Each token contains event-specific metadata and timestamp
- Non-transferable credentials tied to participant addresses
- Cryptographic proof prevents forgery or duplication

### Query System
- Verify attendance for specific events
- Retrieve complete attendance history for any address
- Access event details and current statistics
- Check organizer permissions and event status

## Use Cases

- Conference attendance badges
- Workshop participation certificates
- Community meetup records
- Educational course completion proofs
- Exclusive event access credentials

## Technical Architecture

Built entirely in Clarity smart contract language for the Stacks blockchain, ensuring:
- Decentralized verification without intermediaries
- Permanent, tamper-proof attendance records
- Transparent event management
- Gas-efficient operations

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
clarinet check
clarinet test
```

### Deployment

Deploy to testnet or mainnet using standard Clarinet workflows.

## Contract Structure

The system manages three primary data structures:
1. **Events**: Organizer-controlled event configurations
2. **Attendance Records**: Individual check-in proofs
3. **Statistics**: Real-time event metrics

## Security Considerations

- Only event organizers can issue attendance proofs
- Duplicate check-ins are prevented automatically
- Events cannot exceed declared capacity
- All operations are validated on-chain

## License

MIT License
