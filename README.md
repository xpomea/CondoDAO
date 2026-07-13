# CondoDAO: On-Chain Condominium Governance

A decentralized governance system for a Homeowners' Association (HOA) built with Solidity and Foundry. This project allows residents to propose, vote on, and securely fund condominium maintenance tasks using a quorum-based voting mechanism.

## Architecture Overview

The system consists of two main smart contracts:

*   **CondoToken.sol**: An ERC20 governance token extending OpenZeppelin's `ERC20Votes` standard. It implements block snapshots to secure voting weights and completely mitigate double-voting and flash loan manipulation.
*   **CondoDAO.sol**: The core governance and escrow contract. Proposals have a strict 1-week deadline and require a >50% quorum to pass. The quorum is calculated against the historical total token supply at the exact block the proposal was created.

## Security Features

*   **Snapshot Voting**: Utilizes the EIP-5805 standard to ensure vote weight integrity by locking voting power to a specific past block.
*   **CEI Pattern**: Strict adherence to the Checks-Effects-Interactions pattern during the execution phase to prevent reentrancy attacks when disbursing ETH to contractors.
*   **Zero-Weight Reverts**: Transactions from addresses with zero voting power are immediately reverted to prevent state bloat and save gas.

## Development & Testing

This project uses **Foundry** for local development and testing. The test suite includes:
*   Unit tests for all core state transitions (creating proposals, voting, execution).
*   Time-manipulation tests using Foundry's `vm.warp` and `vm.roll` cheatcodes.
*   Fuzz testing to mathematically prove the integrity of the >50% quorum requirement across randomized token distributions.
*   Edge-case simulations, including double-voting attempts via token transfers.

### Commands

**Build the project:**
```bash
forge build
```

**Run the test suite:**
```bash
forge test -vvv
```

## Frontend Integration Script

The repository includes a Node.js script (`read_dao.mjs`) built with `ethers.js` v6. This script connects to the Sepolia testnet via an RPC provider to dynamically read and output the state of all proposals and check individual voter statuses.

**Run the script:**
```bash
node read_dao.mjs
```
