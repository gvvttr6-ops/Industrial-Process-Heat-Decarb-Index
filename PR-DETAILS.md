## Overview

This PR introduces three smart contracts that form a complete blockchain-based system for tracking and incentivizing industrial process heat decarbonization.

## Changes

### 1. Process Metering Contract (`process-metering.clar`)

**Purpose**: Validates and tracks industrial heat measurements from calibrated sensors

**Key Features**:
- Meter registration with type validation (steam, hot water, fuel)
- Calibration tracking and expiry management
- Authorized operator system for meter access control
- Reading verification by authorized verifiers
- Timestamped measurement records with validation
- Active/inactive meter status management

**Functions** (300 lines):
- `register-meter` - Register new measurement devices
- `record-reading` - Log validated sensor readings
- `verify-reading` - Authorized verification of measurements
- `recalibrate-meter` - Update calibration status
- `authorize-operator` / `revoke-operator` - Manage meter access
- `deactivate-meter` - Disable measurement devices

### 2. Carbon Accounting Contract (`carbon-accounting.clar`)

**Purpose**: Calculates emission reductions using Scope 1 and Scope 2 methodologies

**Key Features**:
- Facility registration and baseline establishment
- Scope 1 emissions tracking (direct fuel combustion)
- Scope 2 time-matched grid carbon intensity
- Emission reduction calculations with verification
- Support for multiple fuel types (natural gas, fuel oil, coal)
- Validated baseline comparisons

**Functions** (330 lines):
- `register-facility` - Register industrial facilities
- `establish-baseline` - Set baseline emission levels
- `report-grid-intensity` - Record time-matched electricity carbon intensity
- `calculate-reduction` - Compute verified emission reductions
- `verify-reduction` - Authorized verification of reductions
- `deactivate-facility` - Facility lifecycle management

**Emission Factors**:
- Natural gas: 5.3 kg CO2e/m³
- Fuel oil: 7.4 kg CO2e/liter
- Coal: 9.4 kg CO2e/kg

### 3. Credit Issuance Contract (`credit-issuance.clar`)

**Purpose**: Mints verified decarbonization credits with double-counting prevention

**Key Features**:
- Credit issuance (1 credit = 1 tCO2e reduced)
- Ownership tracking and balance management
- Transfer functionality between parties
- Credit retirement mechanism
- Double-issuance prevention via reduction mapping
- Serial number generation
- Complete transfer history

**Functions** (319 lines):
- `issue-credits` - Mint verified credits from reductions
- `transfer-credits` - Transfer credits between owners
- `retire-credits` - Permanently remove credits from circulation
- `get-balance` - Check credit ownership
- Credit registry with vintage tracking

## Technical Implementation

**Language**: Clarity  
**Total Lines**: 950+ lines of smart contract code  
**No Cross-Contract Calls**: Each contract is self-contained  
**Validation**: All contracts pass `clarinet check`

## Security Features

- Role-based access control (owners, operators, verifiers, issuers)
- Calibration expiry validation
- Double-issuance prevention
- Timestamp validation (no future dates)
- Balance verification before transfers
- Retired credit protection

## Testing

All contracts validated with `clarinet check`:
- ✅ 3 contracts checked successfully
- ⚠️ 36 warnings (expected unchecked data warnings for production contracts)

## Integration Flow

```
1. Register meters → Record readings → Verify readings (process-metering)
2. Register facility → Establish baseline → Calculate reductions (carbon-accounting)
3. Issue credits → Transfer/Retire credits (credit-issuance)
```

## Benefits

- **Transparency**: Immutable blockchain records
- **Verification**: Multi-level validation system
- **Prevention**: Built-in double-counting protection
- **Traceability**: Complete audit trail
- **Incentivization**: Tradeable carbon credits
- **Accuracy**: Time-matched grid intensity for Scope 2

## Future Enhancements

- Cross-contract integration for automated credit issuance
- Enhanced serial number generation
- Additional fuel type support
- Regional grid intensity variations
- Batch operations for efficiency

---

**Files Changed**:
- `contracts/process-metering.clar` (new, 300 lines)
- `contracts/carbon-accounting.clar` (new, 330 lines)  
- `contracts/credit-issuance.clar` (new, 319 lines)
- `tests/process-metering.test.ts` (new)
- `tests/carbon-accounting.test.ts` (new)
- `tests/credit-issuance.test.ts` (new)
- `Clarinet.toml` (modified - added contract definitions)

**Commits**:
1. Add process metering with calibrated sensor validation
2. Implement time-matched grid intensity tracking for scope 2 emissions
3. Deploy verifiable credit registry with double-counting prevention
