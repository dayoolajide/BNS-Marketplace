# BNS Marketplace Smart Contract

A decentralized marketplace for buying, selling, and managing Bitcoin Name Service (BNS) domains on the Stacks blockchain.

## Overview

This smart contract enables users to register BNS domains, list them for sale, place bids, and transfer ownership in a trustless manner with built-in marketplace fees and comprehensive security features.

## Features

### Core Functionality
- **Domain Registration**: Register new BNS domains with name and namespace
- **Domain Transfers**: Transfer domain ownership between users
- **Marketplace Listings**: List domains for sale with custom prices and expiration times
- **Direct Purchase**: Buy listed domains instantly at fixed prices
- **Bidding System**: Place and accept bids on domains
- **Metadata Management**: Set descriptions and URLs for domains

### Security Features
- Owner-only administrative controls
- Authorization checks on all critical operations
- Prevents duplicate listings
- Emergency pause mechanism
- Listing expiration to prevent stale data
- Input validation on all public functions

### Fee Structure
- **Marketplace Fee**: 2% (200 basis points) on all sales
- Automatic fee calculation and distribution
- Fees sent to platform fee address on each transaction

## Contract Functions

### Public Functions

#### Domain Management
```clarity
(register-domain (name (string-ascii 48)) (namespace (string-ascii 20)))
```
Register a new domain. Domain must not already exist.

```clarity
(transfer-domain (name (string-ascii 48)) (namespace (string-ascii 20)) (recipient principal))
```
Transfer domain ownership to another address. Caller must be domain owner and domain must not be listed.

#### Marketplace Operations
```clarity
(list-domain (name (string-ascii 48)) (namespace (string-ascii 20)) (price uint) (duration uint))
```
List a domain for sale. Parameters:
- `price`: Sale price in microSTX (1 STX = 1,000,000 microSTX)
- `duration`: Number of blocks until listing expires

```clarity
(update-listing (name (string-ascii 48)) (namespace (string-ascii 20)) (new-price uint))
```
Update the price of an active listing. Only seller can update.

```clarity
(cancel-listing (name (string-ascii 48)) (namespace (string-ascii 20)))
```
Cancel an active listing. Only seller can cancel.

```clarity
(buy-domain (name (string-ascii 48)) (namespace (string-ascii 20)))
```
Purchase a listed domain at the fixed price. Automatically transfers payment and domain ownership.

#### Bidding System
```clarity
(place-bid (name (string-ascii 48)) (namespace (string-ascii 20)) (amount uint))
```
Place a bid on a domain. Bidder cannot be the domain owner.

```clarity
(accept-bid (name (string-ascii 48)) (namespace (string-ascii 20)) (from-bidder principal))
```
Accept a bid from a specific bidder. Only domain owner can accept bids.

```clarity
(cancel-bid (name (string-ascii 48)) (namespace (string-ascii 20)))
```
Cancel your own bid on a domain.

#### Metadata
```clarity
(set-metadata (name (string-ascii 48)) (namespace (string-ascii 20)) (desc (string-utf8 256)) (link (optional (string-ascii 256))))
```
Set description and optional URL for a domain. Only domain owner can set metadata.

### Admin Functions
```clarity
(set-fee-address (address principal))
```
Update the platform fee recipient address. Only contract owner can call.

```clarity
(toggle-pause)
```
Pause or unpause the marketplace. Only contract owner can call.

### Read-Only Functions

```clarity
(get-domain-owner (name (string-ascii 48)) (namespace (string-ascii 20)))
```
Returns domain ownership information including owner address and registration block.

```clarity
(get-listing (name (string-ascii 48)) (namespace (string-ascii 20)))
```
Returns listing details: seller, price, listed-at block, expires-at block.

```clarity
(get-bid (name (string-ascii 48)) (namespace (string-ascii 20)) (bidder principal))
```
Returns bid information for a specific bidder.

```clarity
(get-domain-metadata (name (string-ascii 48)) (namespace (string-ascii 20)))
```
Returns domain metadata: description and URL.

```clarity
(get-domain-info (name (string-ascii 48)) (namespace (string-ascii 20)))
```
Returns complete domain information: owner, listing, and metadata in one call.

```clarity
(get-user-listings (user principal))
```
Returns list of all active listings for a user (up to 50).

```clarity
(is-listed (name (string-ascii 48)) (namespace (string-ascii 20)))
```
Check if a domain is currently listed for sale.

```clarity
(calculate-fees (price uint))
```
Calculate marketplace fee and seller proceeds for a given price.

```clarity
(get-total-sales)
```
Returns total number of completed sales.

```clarity
(is-paused)
```
Check if the marketplace is currently paused.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Only contract owner can perform this action |
| u101 | err-not-found | Domain or bid not found |
| u102 | err-already-listed | Domain is already listed |
| u103 | err-not-listed | Domain is not listed |
| u104 | err-insufficient-funds | Insufficient funds for transaction |
| u105 | err-unauthorized | Caller is not authorized |
| u106 | err-invalid-price | Price must be greater than zero |
| u107 | err-transfer-failed | STX transfer failed |
| u108 | err-already-exists | Domain already registered |
| u109 | err-expired | Listing has expired |
| u110 | err-invalid-bid | Invalid bid amount |
| u111 | err-invalid-input | Invalid input parameters |

## Usage Examples

### Register a Domain
```clarity
(contract-call? .bns-marketplace register-domain "alice" "btc")
```

### List Domain for Sale
```clarity
;; List for 100 STX (100,000,000 microSTX) for 1000 blocks
(contract-call? .bns-marketplace list-domain "alice" "btc" u100000000 u1000)
```

### Buy a Domain
```clarity
(contract-call? .bns-marketplace buy-domain "alice" "btc")
```

### Place a Bid
```clarity
;; Bid 50 STX
(contract-call? .bns-marketplace place-bid "alice" "btc" u50000000)
```

### Accept a Bid
```clarity
(contract-call? .bns-marketplace accept-bid "alice" "btc" 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Transaction Flow

### Direct Sale
1. Seller lists domain with `list-domain`
2. Buyer calls `buy-domain`
3. STX transfers automatically:
   - 98% to seller
   - 2% marketplace fee to platform
4. Domain ownership transfers to buyer
5. Listing removed automatically

### Bid Acceptance
1. Bidder places bid with `place-bid`
2. Owner accepts bid with `accept-bid`
3. STX transfers from bidder:
   - 98% to seller
   - 2% marketplace fee to platform
4. Domain ownership transfers to bidder
5. Bid and any listings removed automatically

## Security Considerations

1. **Always verify domain ownership** before listing or transferring
2. **Check listing expiration** before attempting to buy
3. **Validate prices** - all prices are in microSTX (1 STX = 1,000,000 microSTX)
4. **Marketplace can be paused** - check `is-paused` before transactions
5. **Listings prevent transfers** - cancel listing before transferring domain
6. **Bids are not binding** - bidders can cancel anytime before acceptance

## Development

### Prerequisites
- Clarity CLI or Clarinet for testing
- Stacks blockchain knowledge
- Understanding of STX token economics

### Testing
Test all functions thoroughly including:
- Edge cases (expired listings, unauthorized access)
- Fee calculations
- Concurrent bids
- Pause functionality

### Deployment
1. Deploy contract to Stacks blockchain
2. Verify contract owner address
3. Set platform fee address if different from deployer
4. Test with small transactions first

