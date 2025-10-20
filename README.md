# Vintage Collectibles Trading Platform - Authenticated Exchange

A blockchain-based smart contract for trading authenticated vintage collectibles with provenance tracking and secure escrow.

## Features

- **Authenticated Listings**: Sellers can list authenticated vintage items
- **Direct Purchase**: Buyers can acquire items at listed prices
- **Offer System**: Collectors can submit time-limited purchase offers
- **Seller Records**: Track sales, revenue, and active listings
- **Authentication Fees**: Configurable platform fees (0-10%)
- **Escrow Protection**: Secure fund handling for all transactions

## Contract Functions

### Public Functions

- `authenticate-and-list`: Add authenticated item to platform
- `purchase-vintage-item`: Buy item at listed price
- `submit-collector-offer`: Place time-limited offer
- `accept-collector-offer`: Accept collector's offer
- `delist-vintage-item`: Remove item from listing
- `reclaim-expired-collector-offer`: Retrieve expired offer funds
- `update-authentication-fee`: Admin fee adjustment

### Read-Only Functions

- `get-vintage-item`: Retrieve item details
- `get-collector-offer`: Check offer information
- `get-seller-records`: View seller statistics
- `get-authentication-fee`: Current fee percentage
- `get-platform-volume`: Total transaction volume
- `calculate-authentication-fee`: Preview fee split

## Security Features

- Comprehensive input validation
- Ownership verification
- Self-purchase prevention
- Escrow-based fund protection
- Expiration-based offer management
- Admin-only configuration

## Error Codes

- `4001`: Unauthorized access
- `4002`: Item not found
- `4003`: Duplicate item
- `4004`: Insufficient balance
- `4005`: Invalid price
- `4006`: Self-purchase blocked
- `4007`: Seller mismatch
- `4008`: Invalid input
- `4009`: Offer expired
- `4010`: Offer inactive
