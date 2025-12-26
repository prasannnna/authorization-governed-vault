# Authorization-Governed Vault System

## Overview

This project implements a **secure, authorization-governed vault system** for controlled asset withdrawals.

The design intentionally separates:
- **Asset custody** (Vault)
- **Permission validation** (Authorization Manager)

This mirrors real-world Web3 architectures where trust boundaries are split to reduce risk and enforce strict invariants.

Withdrawals are permitted **only after an off-chain authorization is validated on-chain**, and **each authorization can be consumed exactly once**.

---

## System Architecture

The system consists of **two on-chain smart contracts**:

### 1. SecureVault
**Responsibilities**
- Holds native blockchain currency (ETH)
- Accepts deposits from any address
- Executes withdrawals only after authorization confirmation
- Never verifies cryptographic signatures itself

### 2. AuthorizationManager
**Responsibilities**
- Validates off-chain generated withdrawal permissions
- Verifies cryptographic signatures
- Tracks authorization usage
- Prevents replay or duplicate withdrawals

> The Vault **relies exclusively** on the AuthorizationManager for permission checks.

---

## Authorization Model

Each withdrawal authorization is generated **off-chain** and is **cryptographically bound** to:

- Vault contract address  
- Blockchain network (Chain ID)  
- Recipient address  
- Withdrawal amount  
- Unique nonce (prevents replay)

### Deterministic Authorization Hash

```text
keccak256(
  vaultAddress,
  chainId,
  recipient,
  amount,
  nonce
)
```
This hash is signed off-chain by an authorized signer and verified on-chain by the AuthorizationManager.

Each authorization is valid for exactly one successful withdrawal.

### Security Guarantees

The system enforces the following invariants under all execution paths:


- Authorizations cannot be reused

- Vault balance can never become negative

- Unauthorized callers cannot influence withdrawals

- State is updated before transferring funds

- Cross-contract calls cannot produce duplicated effects

- Initialization logic executes only once

- System behaves deterministically under repeated or unexpected calls

## Repository Structure
```
/
├─ contracts/
│  ├─ SecureVault.sol
│  └─ AuthorizationManager.sol
├─ scripts/
│  └─ deploy.js
├─ docker/
│  ├─ Dockerfile
│  └─ entrypoint.sh
├─ docker-compose.yml
└─ README.md
```
## Prerequisites


- Node.js (v18+)

- npm

- Hardhat

### Local Execution
Step 1: Install Dependencies
```
npm install
```
Step 2: Start Local Blockchain
```
npx hardhat node
```

This starts a local EVM at:

http://127.0.0.1:8545

Step 3: Deploy Contracts

(Open a new terminal)
```
npx hardhat run scripts/deploy.js --network localhost
```

The script outputs:

Deployer address

Chain ID

AuthorizationManager address

SecureVault address

Copy the deployed contract addresses for testing.

### Manual Testing Flow (Step-by-Step)

All steps below are reproducible using Hardhat console.

Step 4: Open Console
```
npx hardhat console --network localhost
```
Step 5: Load Accounts
```
const [deployer, user, attacker] = await ethers.getSigners();
```
Step 6: Attach to Deployed Contracts
```
const vault = await ethers.getContractAt(
  "SecureVault",
  "VAULT_ADDRESS"
);

const auth = await ethers.getContractAt(
  "AuthorizationManager",
  "AUTH_MANAGER_ADDRESS"
);
```
Step 7: Deposit ETH into Vault
```
await deployer.sendTransaction({
  to: await vault.getAddress(),
  value: ethers.parseEther("1")
});
```

Verify:

await ethers.provider.getBalance(await vault.getAddress())


Expected: 1 ETH

Step 8: Generate Authorization (Off-Chain Logic)
> Note: Authorization generation is performed off-chain using ethers.js.

```
const amount = ethers.parseEther("0.5");
const nonce = 1;

const network = await ethers.provider.getNetwork();
const chainId = network.chainId;

const hash = ethers.solidityPackedKeccak256(
  ["address","uint256","address","uint256","uint256"],
  [
    await vault.getAddress(),
    chainId,
    user.address,
    amount,
    nonce
  ]
);

const signature = await deployer.signMessage(
  ethers.getBytes(hash)
);
```
Step 9: Authorized Withdrawal (Success Case)
```
await vault.withdraw(
  user.address,
  amount,
  nonce,
  signature
);

```
Expected:

Transaction succeeds

ETH transferred to user

Authorization consumed

Step 10: Replay Attack Test 
```
await vault.withdraw(
  user.address,
  amount,
  nonce,
  signature
);
```

Expected:

reverted with reason string 'Authorization already used'


This confirms exact-once authorization enforcement.

Step 11: Invalid Signature Test
```
await vault.withdraw(
  user.address,
  ethers.parseEther("0.6"),
  nonce,
  signature
);
```

Expected:

Invalid signature

Events Emitted

Deposit(address from, uint256 amount)

AuthorizationConsumed(bytes32 authHash)

Withdrawal(address to, uint256 amount)

## Dockerized Execution 
```
docker-compose up --build
```

This:

Starts a local blockchain

Compiles contracts

Deploys AuthorizationManager

Deploys SecureVault

Outputs deployed addresses

## Conclusion

This implementation demonstrates a secure multi-contract authorization flow
with strict replay protection and deterministic state transitions. The system
is fully reproducible locally and enforces exact-once withdrawal semantics.
