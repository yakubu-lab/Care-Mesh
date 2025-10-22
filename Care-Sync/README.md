# MediVault - Decentralized Healthcare Records Management

## Overview

MediVault is a secure, blockchain-based medical records management system built on the Stacks blockchain using Clarity smart contracts. It provides a decentralized solution for storing and managing patient medical records with granular access control and audit trails.

## Features

- **Secure Medical Cabinets**: Physicians can create dedicated medical cabinets for patients
- **Record Management**: Store, retrieve, update, and delete medical records with cryptographic hashing
- **Access Control**: Three-tier clearance system for managing practitioner permissions
- **Audit Trail**: Automatic tracking of record access and modifications
- **Cabinet Sealing**: Ability to seal/unseal cabinets to prevent unauthorized modifications
- **Physician Transfer**: Transfer primary care responsibilities between physicians
- **Emergency Lockdown**: System-wide emergency lock functionality for administrators

## Architecture

### Data Structures

#### Medical Cabinets
- **cabinet-id**: Unique identifier for each patient cabinet
- **physician**: Primary physician (principal address)
- **patient-name**: Patient identifier (up to 64 ASCII characters)
- **established-at**: Block height when cabinet was created
- **is-sealed**: Boolean flag indicating if cabinet is sealed
- **consultation-count**: Number of times cabinet has been accessed

#### Patient Records
- **record-hash**: Cryptographic hash of the medical record (32-byte buffer)
- **diagnosis-notes**: Clinical notes (up to 256 ASCII characters)
- **recorded-at**: Block height when record was created
- **last-reviewed**: Block height of last access
- **confidentiality-level**: Security level (0-3)

#### Access Grants
- **clearance-level**: Permission level granted to practitioner
- **authorized-at**: Block height when access was granted
- **authorized-by**: Principal who authorized the access

### Clearance Levels

1. **CLEARANCE_VIEW (u1)**: Read-only access to records
2. **CLEARANCE_MODIFY (u2)**: Ability to create and update records
3. **CLEARANCE_MANAGE (u3)**: Full management including deletion and access control

## Public Functions

### Cabinet Management

#### establish-cabinet
```clarity
(establish-cabinet (patient-name (string-ascii 64)))
```
Creates a new medical cabinet for a patient. Returns the cabinet ID.

#### toggle-cabinet-seal
```clarity
(toggle-cabinet-seal (cabinet-id uint) (sealed bool))
```
Seals or unseals a cabinet. Sealed cabinets cannot be modified.

#### transfer-primary-care
```clarity
(transfer-primary-care (cabinet-id uint) (new-physician principal))
```
Transfers primary physician responsibility to another practitioner.

### Record Management

#### file-record
```clarity
(file-record (cabinet-id uint) (record-id (string-ascii 32)) (record-hash (buff 32)) (diagnosis-notes (string-ascii 256)) (confidentiality-level uint))
```
Stores a new medical record in the specified cabinet.

#### review-record
```clarity
(review-record (cabinet-id uint) (record-id (string-ascii 32)))
```
Retrieves a medical record and updates the last-reviewed timestamp.

#### update-diagnosis
```clarity
(update-diagnosis (cabinet-id uint) (record-id (string-ascii 32)) (new-notes (string-ascii 256)))
```
Updates the diagnosis notes for an existing record.

#### remove-record
```clarity
(remove-record (cabinet-id uint) (record-id (string-ascii 32)))
```
Permanently deletes a medical record from the cabinet.

### Access Control

#### authorize-practitioner
```clarity
(authorize-practitioner (cabinet-id uint) (practitioner principal) (clearance-level uint))
```
Grants access to a practitioner with specified clearance level.

#### revoke-access
```clarity
(revoke-access (cabinet-id uint) (practitioner principal))
```
Revokes a practitioner's access to a cabinet.

### System Administration

#### emergency-lockdown
```clarity
(emergency-lockdown (locked bool))
```
Enables or disables system-wide lockdown. Only callable by system administrator.

## Read-Only Functions

- **get-cabinet-info**: Retrieve cabinet details
- **get-practitioner-clearance**: Check practitioner's access level
- **get-practitioner-cabinets**: List all cabinets accessible to a practitioner
- **record-exists**: Check if a record exists
- **get-next-cabinet-id**: Get the next available cabinet ID
- **is-system-locked**: Check system lock status

## Error Codes

- **ERR_NOT_AUTHORIZED (u100)**: Caller lacks required permissions
- **ERR_RECORD_NOT_FOUND (u101)**: Specified record does not exist
- **ERR_RECORD_EXISTS (u102)**: Record already exists
- **ERR_INVALID_INPUT (u103)**: Invalid input parameters
- **ERR_CABINET_NOT_FOUND (u104)**: Cabinet does not exist
- **ERR_ACCESS_DENIED (u105)**: Insufficient clearance level
- **ERR_CABINET_SEALED (u106)**: Cabinet is sealed and cannot be modified
- **ERR_INVALID_VERIFICATION (u107)**: Verification failed

## Security Considerations

1. **Access Control**: Multi-level clearance system ensures appropriate access restrictions
2. **Cabinet Sealing**: Prevents unauthorized modifications to archived records
3. **Audit Trail**: All record accesses and modifications are tracked on-chain
4. **System Lockdown**: Emergency mechanism to halt all operations if needed
5. **Primary Physician Authority**: Only primary physicians can manage access grants
6. **Validation**: Input validation on all user-provided data

## Usage Examples

### Creating a Cabinet
```clarity
(contract-call? .medivault establish-cabinet "John Doe")
```

### Filing a Record
```clarity
(contract-call? .medivault file-record u1 "REC001" 0x1234... "Patient presents with..." u2)
```

### Granting Access
```clarity
(contract-call? .medivault authorize-practitioner u1 'ST1SPECIALIST CLEARANCE_VIEW)
```

## Limitations

- Maximum 100 cabinets per practitioner
- Record IDs limited to 32 ASCII characters
- Diagnosis notes limited to 256 ASCII characters
- Patient names limited to 64 ASCII characters
- Confidentiality levels range from 0-3

## Deployment

Deploy the contract to the Stacks blockchain using the Clarinet development environment or directly through the Stacks blockchain interface. Ensure the deploying address is recorded as it will become the system administrator.