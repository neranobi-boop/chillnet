## Overview

ChillNet is a blockchain-based cold chain verification system designed to monitor and track perishable goods throughout their supply chain journey. The system uses sensor data to ensure temperature-sensitive products maintain proper storage conditions, providing immutable verification of cold chain compliance.

## Features

### Shipment Management
- Create and track shipments with unique identifiers
- Record origin, destination, and product details
- Set temperature thresholds for monitoring
- Track shipment lifecycle from creation to delivery

### Sensor Data Recording
- Record temperature, humidity, and location readings
- Timestamp each sensor reading for audit trails
- Detect threshold violations automatically
- Maintain complete sensor history per shipment

### Compliance Verification
- Real-time monitoring of cold chain compliance
- Automatic flagging of temperature violations
- Immutable audit trail for regulatory compliance
- Quality assurance reporting

### Access Control
- Owner-based permission system
- Authorized verifier roles
- Secure shipment management
- Multi-party verification support

## Smart Contract Architecture

The ChillNet contract implements:
- **Shipment Registry**: Maps shipment IDs to complete shipment data
- **Sensor Data Storage**: Time-series data for each shipment
- **Compliance Tracking**: Violation detection and reporting
- **Authorization System**: Role-based access control

## Data Structures

### Shipment
- Shipment ID (unique identifier)
- Owner (principal)
- Origin and destination
- Product information
- Temperature thresholds (min/max)
- Status (pending, in-transit, delivered, violated)
- Creation and delivery timestamps
- Violation count

### Sensor Reading
- Timestamp
- Temperature (°C × 100 for precision)
- Humidity (percentage)
- Location (lat/long × 1000000 for precision)
- Is compliant flag

## Usage

### Creating a Shipment
Initialize a new shipment with product details, route information, and temperature requirements.

### Recording Sensor Data
Log sensor readings throughout the journey. The system automatically checks compliance and flags violations.

### Verifying Compliance
Query shipment status, view sensor history, and generate compliance reports.

### Completing Delivery
Mark shipments as delivered and finalize the cold chain verification record.

## Technical Details

- **Language**: Clarity
- **Platform**: Stacks Blockchain
- **Precision**: Temperature (2 decimals), Coordinates (6 decimals)
- **Storage**: On-chain immutable records

## Security Features

- Owner-only shipment creation and modification
- Authorized verifier system for sensor data
- Immutable audit trails
- Tamper-proof compliance records

## Use Cases

- Pharmaceutical distribution
- Food and beverage logistics
- Vaccine cold chain monitoring
- Chemical transport verification
- Agricultural product shipping
- Laboratory sample transport

## Development

Built with Clarinet CLI for Stacks blockchain development.

### Commands
```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy locally
clarinet integrate
```

## License

MIT
