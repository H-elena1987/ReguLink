# ReguLink - Regulatory Compliance Reporting Smart Contract

A decentralized smart contract for managing regulatory compliance reporting on the Stacks blockchain. This contract enables government agencies to define reporting requirements and allows businesses to submit compliance data on-chain with timestamped proof of submission.

## Overview

ReguLink provides a transparent, immutable system for regulatory compliance reporting where:
- **Regulatory agencies** can create and manage reporting requirements
- **Businesses** can submit compliance reports with cryptographic proof
- **All parties** can verify submission status and timeliness on-chain

## Features

- ✅ **Agency Authorization**: Contract owner can authorize/deauthorize regulatory agencies
- 📋 **Requirement Management**: Agencies can create reporting requirements with deadlines
- 📊 **Compliance Submission**: Businesses submit data hashes with automatic late/on-time status
- 🔒 **Immutable Records**: All submissions are permanently recorded on-chain
- ⏰ **Deadline Tracking**: Automatic detection of late submissions
- 🔍 **Transparent Verification**: Anyone can verify submission status and details

## Contract Architecture

### Data Structures

#### Reporting Requirements
```clarity
{
  id: uint,
  title: string-utf8,
  agency: principal,
  description-uri: string-ascii,
  reporting-deadline: uint,
  is-active: bool
}
```

#### Submissions
```clarity
{
  requirement-id: uint,
  business: principal,
  submission-block: uint,
  data-hash: buff,
  status: string-ascii  // "submitted" or "late"
}
```

## Functions

### Admin Functions

#### `authorize-agency`
Authorizes a regulatory agency to create reporting requirements.

**Parameters:**
- `agency` (principal): The principal address of the agency to authorize

**Access:** Contract owner only

**Returns:** `(ok true)`

**Example:**
```clarity
(contract-call? .regulink authorize-agency 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### `deauthorize-agency`
Revokes an agency's authorization.

**Parameters:**
- `agency` (principal): The principal address of the agency to deauthorize

**Access:** Contract owner only

**Returns:** `(ok true)`

### Agency Functions

#### `create-requirement`
Creates a new reporting requirement.

**Parameters:**
- `title` (string-utf8 256): The title of the requirement
- `description-uri` (string-ascii 256): URI pointing to detailed requirement description
- `deadline-in-blocks` (uint): Number of blocks from now until the deadline

**Access:** Authorized agencies only

**Returns:** `(ok requirement-id)`

**Example:**
```clarity
(contract-call? .regulink create-requirement 
  u"Q4 2025 Environmental Impact Report"
  "https://agency.gov/requirements/env-q4-2025.pdf"
  u1000)
```

#### `update-requirement-status`
Updates the active status of a requirement.

**Parameters:**
- `requirement-id` (uint): The ID of the requirement
- `is-active` (bool): New active status

**Access:** Agency that created the requirement only

**Returns:** `(ok true)`

**Example:**
```clarity
(contract-call? .regulink update-requirement-status u1 false)
```

### Business Functions

#### `submit-report`
Submits a compliance report for a specific requirement.

**Parameters:**
- `requirement-id` (uint): The ID of the reporting requirement
- `data-hash` (buff 64): Hash of the off-chain compliance data

**Access:** Any principal (businesses)

**Returns:** `(ok "submitted")` or `(ok "late")`

**Validations:**
- Requirement must exist and be active
- Cannot submit twice for the same requirement
- Data hash must not be empty

**Example:**
```clarity
(contract-call? .regulink submit-report 
  u1 
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef)
```

### Read-Only Functions

#### `get-requirement-details`
Retrieves the details of a reporting requirement.

**Parameters:**
- `requirement-id` (uint): The ID of the requirement

**Returns:** `(optional requirement-data)`

**Example:**
```clarity
(contract-call? .regulink get-requirement-details u1)
```

#### `get-submission-details`
Retrieves submission details for a business and requirement.

**Parameters:**
- `requirement-id` (uint): The ID of the requirement
- `business` (principal): The principal of the business

**Returns:** `(optional submission-data)`

**Example:**
```clarity
(contract-call? .regulink get-submission-details 
  u1 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### `is-agency-authorized`
Checks if an agency is authorized.

**Parameters:**
- `agency` (principal): The principal of the agency

**Returns:** `bool`

**Example:**
```clarity
(contract-call? .regulink is-agency-authorized 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### `get-requirement-count`
Gets the total number of requirements created.

**Returns:** `(ok uint)`

**Example:**
```clarity
(contract-call? .regulink get-requirement-count)
```

#### `is-submission-late`
Checks if a submission was late.

**Parameters:**
- `requirement-id` (uint): The ID of the requirement
- `business` (principal): The principal of the business

**Returns:** `(ok bool)` or `(err ERR-SUBMISSION-NOT-FOUND)`

**Example:**
```clarity
(contract-call? .regulink is-submission-late 
  u1 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u400 | ERR-NOT-AUTHORIZED | Caller is not authorized to perform this action |
| u401 | ERR-REQUIREMENT-NOT-FOUND | The specified requirement does not exist |
| u402 | ERR-SUBMISSION-NOT-FOUND | The specified submission does not exist |
| u403 | ERR-REPORTING-PERIOD-CLOSED | The requirement is not active |
| u404 | ERR-ALREADY-SUBMITTED | A submission already exists for this requirement and business |
| u405 | ERR-INVALID-DATA-HASH | The provided data hash is invalid or empty |
| u406 | ERR-BLOCK-INFO-NOT-FOUND | Block information could not be retrieved |

## Usage Workflow

### 1. Setup Phase
```clarity
;; Contract owner authorizes a regulatory agency
(contract-call? .regulink authorize-agency 'ST1AGENCY...)
```

### 2. Requirement Creation
```clarity
;; Agency creates a reporting requirement
(contract-call? .regulink create-requirement 
  u"Annual Financial Disclosure"
  "https://sec.gov/requirements/afd-2025.pdf"
  u5000) ;; Deadline is 5000 blocks from now
```

### 3. Business Compliance
```clarity
;; Business prepares compliance data off-chain
;; Generates SHA-256 hash of data
;; Submits hash on-chain
(contract-call? .regulink submit-report u1 0xABCD...)
```

### 4. Verification
```clarity
;; Anyone can verify the submission
(contract-call? .regulink get-submission-details u1 'ST1BUSINESS...)
```

## Best Practices

### For Agencies
- Store detailed requirement documents off-chain (IPFS, Arweave, etc.)
- Use the `description-uri` to point to comprehensive documentation
- Set realistic deadlines considering block time (~10 minutes on Stacks)
- Deactivate requirements after the reporting period ends

### For Businesses
- Generate cryptographic hashes (SHA-256 or SHA-512) of compliance data
- Store original data securely off-chain
- Submit reports before the deadline to avoid "late" status
- Verify submission immediately after submitting

### For Integration
- Monitor contract events for new requirements
- Build off-chain indexing for efficient querying
- Implement notification systems for approaching deadlines
- Cache requirement details to reduce on-chain reads

## Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v0.31.1 or higher
- [Stacks CLI](https://docs.stacks.co/docs/write-smart-contracts/cli-wallet-quickstart)

### Testing
```bash
# Check contract syntax and types
clarinet check

# Run test suite
clarinet test

# Open console for interactive testing
clarinet console
```

### Deployment
```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Security Considerations

- ✅ **Access Control**: Owner and agency permissions are strictly enforced
- ✅ **Immutability**: Submissions cannot be modified after creation
- ✅ **Duplicate Prevention**: Businesses cannot submit twice for the same requirement
- ✅ **Data Integrity**: Only hashes are stored on-chain, protecting sensitive data
- ⚠️ **No Appeals Process**: Late submissions are permanently marked as "late"
- ⚠️ **No Deletion**: Requirements and submissions are permanent

## Future Enhancements

Potential improvements for future versions:
- Multi-signature approval for submissions
- Amendment/correction mechanism for submissions
- Compliance scoring system
- Integration with decentralized storage (IPFS)
- Automated deadline reminders via oracles
- Batch submission support
- Requirement templates

## License

MIT License - See LICENSE file for details

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure `clarinet check` passes
5. Submit a pull request

## Support

For questions, issues, or feature requests:
- Open an issue on GitHub
- Contact: [Your contact information]
- Documentation: [Link to extended docs]

## Acknowledgments

Built on the [Stacks](https://www.stacks.co/) blockchain using [Clarity](https://clarity-lang.org/) smart contract language.

---

**Version:** 1.0.0  
**Last Updated:** October 2025  
**Clarity Version:** Compatible with Clarinet 0.31.1+