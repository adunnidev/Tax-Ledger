# Tax Ledger

Automated tax calculation and compliance tracking for blockchain-based income.

## What It Does

Tax Ledger automatically calculates, tracks, and manages tax obligations for on-chain transactions. Every income transaction is recorded with instant tax computation based on customizable rates and exemptions.

## Key Features

- **Automatic Calculation**: Tax computed instantly on every transaction
- **Progressive Rates**: Income-based tax brackets (10%-25%)
- **Exemptions**: Category-based tax exemptions
- **Filing System**: Annual tax return filing and verification
- **Compliance Tracking**: Real-time tax liability monitoring
- **Payment Processing**: Direct tax payment with balance tracking

## How It Works

1. **Register**: Users register as taxpayers
2. **Record Income**: Log transactions with automatic tax calculation
3. **Track Liability**: System maintains running tax balance
4. **Pay Tax**: Make payments to reduce liability
5. **File Returns**: Submit annual tax filings

## Core Functions

**For Taxpayers:**
- `register-taxpayer` - Enroll in tax system
- `record-income` - Log taxable income (auto-calculates tax)
- `pay-tax` - Make tax payment
- `file-tax-return` - Submit annual filing
- `get-tax-liability` - Check amount owed

**For Administrators:**
- `verify-filing` - Approve tax returns
- `grant-exemption` - Add category exemptions
- `update-tax-rate` - Adjust individual rates
- `set-tax-bracket` - Define progressive brackets

## Tax Rates

**Progressive Brackets:**
- Up to 1M: 10%
- 1M - 5M: 15%
- 5M - 10M: 20%
- Over 10M: 25%

Default rate: 15% (customizable per taxpayer)

## Example Transaction
```
Income: 1,000 STX
Category: "freelance"
Tax Rate: 15%
Tax Owed: 150 STX
Net Income: 850 STX