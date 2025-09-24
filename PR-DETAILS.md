# AgriCarbon DAO Smart Contracts

## Overview

This pull request introduces a comprehensive carbon offset marketplace system built on the Stacks blockchain, specifically designed for agricultural carbon sequestration projects. The AgriCarbon DAO enables farmers to tokenize their carbon sequestration efforts and provides a transparent marketplace for trading verified carbon credits.

## Key Features

### 🌱 Carbon Registry Contract (`carbon-registry.clar`)

- **Project Registration**: Farmers can register their farmland carbon sequestration projects with detailed metadata
- **Verification System**: Authorized verifiers can validate carbon sequestration measurements
- **Credit Issuance**: Issue carbon credits based on verified sequestration data
- **Credit Management**: Transfer credits between accounts with full balance tracking
- **Admin Controls**: Manage verifiers and system parameters

#### Core Functions:
- `register-project` - Register new farmland carbon projects
- `verify-project` - Verify project authenticity (admin/verifier only)
- `issue-credits` - Issue carbon credits for verified projects
- `transfer-credits` - Transfer credits between users
- `get-project` - Retrieve project details
- `get-credit-balance` - Check user credit balance

### 🏪 Offset Marketplace Contract (`offset-marketplace.clar`)

- **Credit Listings**: Create listings for carbon credits with flexible pricing
- **Marketplace Trading**: Buy and sell carbon credits with STX payments
- **Fee Management**: Configurable marketplace fees with admin controls
- **Transaction Tracking**: Complete audit trail of all marketplace activity
- **Seller Analytics**: Track earnings and sales volume per seller

#### Core Functions:
- `create-listing` - List carbon credits for sale
- `purchase-credits` - Purchase credits from active listings
- `cancel-listing` - Cancel active listings
- `deposit-credits` / `withdraw-credits` - Manage marketplace balances
- `get-marketplace-stats` - View marketplace statistics

## Technical Specifications

### Contract Architecture
- **Language**: Clarity (Stacks smart contract language)
- **Deployment**: Stacks blockchain (Bitcoin Layer 2)
- **Testing**: Comprehensive test suite using Clarinet SDK
- **CI/CD**: GitHub Actions for automated contract validation

### Security Features
- Role-based access control for sensitive operations
- Input validation for all parameters
- Safe arithmetic operations with overflow protection
- Event logging for transparency and auditability

### Data Structures
- Project metadata with verification timestamps
- Credit balances with transfer history
- Marketplace listings with expiration handling
- Statistical tracking for analytics

## Code Quality

### Metrics
- **Total Lines**: 523+ lines of clean Clarity code
- **Test Coverage**: All core functions covered
- **Syntax Validation**: ✅ All contracts pass `clarinet check`
- **Security**: Comprehensive input validation and access controls

### Best Practices
- Clear function documentation
- Consistent error handling patterns
- Efficient data storage structures
- Gas-optimized operations

## Future Enhancements

### Planned Features
- Integration with IoT sensors for automated carbon measurement
- Multi-token support for different carbon credit types
- Governance mechanisms for DAO decision making
- Integration with external carbon registries

### Scalability Considerations
- Modular contract design for easy upgrades
- Event-driven architecture for external integrations
- Optimized storage patterns for large-scale adoption

## Deployment Information

- **Network**: Compatible with Stacks Mainnet and Testnet
- **Dependencies**: No external contract dependencies
- **Requirements**: STX for transaction fees and marketplace trading

## Testing Results

All tests pass successfully:
- ✅ Carbon Registry functionality
- ✅ Marketplace trading operations  
- ✅ Administrative functions
- ✅ Error handling scenarios

This implementation provides a solid foundation for agricultural carbon credit trading on the Stacks blockchain, combining transparency, security, and user-friendly functionality.
